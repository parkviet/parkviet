# frozen_string_literal: true

module Spree
  module Api
    module V3
      module Admin
        module Pos
          # Google OAuth 2.0 sign-in, manual-account linking, and store registration
          # for POS administrators and staff.
          class GoogleAuthController < Spree::Api::V3::Admin::BaseController
            include Spree::Api::V3::Admin::AuthCookies

            OAUTH_STATE_PURPOSE = 'spree/pos/google_oauth_state'
            PENDING_PURPOSE = 'spree/pos/google_oauth_pending'
            OAUTH_STATE_EXPIRY = 15.minutes
            PENDING_EXPIRY = 10.minutes
            PENDING_COOKIE_NAME = :spree_pos_google_pending
            PENDING_COOKIE_PATH = '/api/v3/admin/auth/google'
            LIMIT_STORE = Rails.cache.is_a?(ActiveSupport::Cache::NullStore) ? ActiveSupport::Cache::MemoryStore.new : Rails.cache

            skip_scope_check!
            skip_before_action :authenticate_admin!
            before_action :no_store

            rate_limit to: 20, within: 15.minutes, only: %i[start callback], store: LIMIT_STORE, name: 'pos_google_oauth',
                       with: -> { redirect_to_app_login(default_app_base, error: 'rate_limit_exceeded') }
            rate_limit to: 10, within: 15.minutes, only: %i[link register], store: LIMIT_STORE, name: 'pos_google_confirm',
                       with: -> { render_error(code: 'rate_limit_exceeded', message: 'Too many attempts. Please try again later.', status: :too_many_requests) }

            # GET /api/v3/admin/auth/google
            def show
              render json: {
                data: {
                  enabled: Spree::Pos::GoogleOauth.enabled?
                }
              }
            end

            # GET /api/v3/admin/auth/google/start
            def start
              app_base = resolve_app_base
              unless Spree::Pos::GoogleOauth.enabled?
                return redirect_to_app_login(app_base, error: 'google_disabled')
              end

              nonce = oauth_nonce_from_cookie || SecureRandom.hex(16)
              set_oauth_nonce_cookie(nonce, expires_in: OAUTH_STATE_EXPIRY)

              state = issue_oauth_state(
                nonce: nonce,
                app_base: app_base,
                redirect: sanitize_redirect(params[:redirect])
              )

              redirect_to Spree::Pos::GoogleOauth.authorization_url(
                state: state,
                redirect_uri: Spree::Pos::GoogleOauth.redirect_uri(request: request)
              ), allow_other_host: true
            end

            # GET /api/v3/admin/auth/google/callback
            def callback
              state_payload = verify_oauth_state
              return redirect_to_app_login(default_app_base, error: 'invalid_state') if state_payload.nil?

              app_base = validated_app_base(state_payload['app_base']) || default_app_base
              target_redirect = sanitize_redirect(state_payload['redirect'])
              clear_oauth_nonce_cookie

              unless Spree::Pos::GoogleOauth.enabled?
                return redirect_to_app_login(app_base, error: 'google_disabled')
              end

              if params[:error].present?
                return redirect_to_app_login(app_base, error: 'access_denied')
              end

              if params[:code].blank?
                return redirect_to_app_login(app_base, error: 'authentication_failed')
              end

              profile = Spree::Pos::GoogleOauth.exchange_code(
                code: params[:code],
                redirect_uri: Spree::Pos::GoogleOauth.redirect_uri(request: request)
              )

              handle_verified_profile(profile, app_base: app_base, target_redirect: target_redirect)
            rescue Spree::Pos::GoogleOauth::Error => e
              redirect_to_app_login(app_base || default_app_base, error: e.code)
            end

            # GET /api/v3/admin/auth/google/pending
            def pending
              payload = read_pending_cookie
              if payload.nil?
                return render_error(
                  code: 'pending_expired',
                  message: 'Google sign-in session has expired. Please try again.',
                  status: :not_found
                )
              end

              render json: {
                data: {
                  mode: payload['mode'],
                  email: payload['email'],
                  name: payload['name'],
                  avatar_url: payload['avatar_url'],
                  redirect: payload['redirect']
                }
              }
            end

            # DELETE /api/v3/admin/auth/google/pending
            def clear_pending
              clear_pending_cookie
              head :no_content
            end

            # POST /api/v3/admin/auth/google/link
            # Confirms ownership of an existing manually-created AdminUser via password
            # and links their verified Google identity.
            def link
              payload = read_pending_cookie
              if payload.nil? || payload['mode'] != 'link'
                return render_error(
                  code: 'pending_expired',
                  message: 'Google linking session has expired. Please sign in with Google again.',
                  status: :unprocessable_content
                )
              end

              user = Spree.admin_user_class.find_by(id: payload['admin_user_id'])
              if user.nil?
                clear_pending_cookie
                return render_error(code: 'account_not_found', message: 'Account not found.', status: :not_found)
              end

              return render_account_deactivated if account_deactivated?(user)

              password = params[:password].to_s
              unless user.password_digest.present? && user.authenticate(password)
                return render_error(
                  code: 'invalid_password',
                  message: 'Incorrect password. Please try again.',
                  status: :unauthorized
                )
              end

              Spree::Pos::OauthIdentity.create!(
                admin_user: user,
                provider: 'google',
                uid: payload['sub'],
                email: payload['email'],
                name: payload['name'],
                avatar_url: payload['avatar_url'],
                linked_at: Time.current
              )

              clear_pending_cookie
              issue_admin_session!(user)

              render json: auth_response(user).merge(redirect: sanitize_redirect(payload['redirect']))
            rescue ActiveRecord::RecordNotUnique, ActiveRecord::RecordInvalid
              clear_pending_cookie
              render_error(
                code: 'already_linked',
                message: 'This account is already linked to a Google account.',
                status: :conflict
              )
            end

            # POST /api/v3/admin/auth/google/register
            # Creates a new AdminUser (linked to Google) and their first store when
            # public registration is enabled.
            def register
              unless Spree::Pos::PublicRegistration.enabled?
                return render_error(code: 'registration_disabled', message: 'Public registration is disabled.', status: :forbidden)
              end

              payload = read_pending_cookie
              if payload.nil? || payload['mode'] != 'register'
                return render_error(
                  code: 'pending_expired',
                  message: 'Google sign-in session has expired. Please try again.',
                  status: :unprocessable_content
                )
              end

              store_name = params[:store_name].to_s.strip
              if store_name.empty?
                return render_validation_errors(store_name: ["Store name can't be blank"])
              end
              if store_name.length > 120
                return render_validation_errors(store_name: ['Store name is too long (maximum 120 characters)'])
              end

              country = resolve_country
              if country.nil?
                return render_validation_errors(country_code: ['Unknown country'])
              end

              first_name, last_name = split_name(payload)
              user = nil
              store = nil

              ApplicationRecord.transaction do
                user = Spree.admin_user_class.create!(
                  email: payload['email'],
                  first_name: first_name,
                  last_name: last_name
                )

                Spree::Pos::OauthIdentity.create!(
                  admin_user: user,
                  provider: 'google',
                  uid: payload['sub'],
                  email: payload['email'],
                  name: payload['name'],
                  avatar_url: payload['avatar_url'],
                  linked_at: Time.current
                )

                store = Spree::Stores::CreateAdditional.call(
                  owner: user,
                  country: country,
                  attributes: store_attributes(store_name, payload['email']),
                  locale: params[:locale].presence,
                  currency: params[:currency].presence
                )
              end

              clear_pending_cookie
              issue_admin_session!(user)

              render json: auth_response(user).merge(
                store: {
                  id: store.prefixed_id,
                  name: store.name,
                  code: store.code
                }
              ), status: :created
            rescue ActiveRecord::RecordNotUnique
              render_validation_errors(email: ['An account with this email already exists.'], code: 'email_taken')
            rescue ActiveRecord::RecordInvalid => e
              code = e.record.errors.of_kind?(:email, :taken) ? 'email_taken' : 'validation_error'
              render_validation_errors(e.record.errors.to_hash(true), code: code)
            end

            private

            def handle_verified_profile(profile, app_base:, target_redirect:)
              identity = Spree::Pos::OauthIdentity.for_provider('google').find_by(uid: profile.sub)
              if identity
                user = identity.admin_user
                return redirect_to_app_login(app_base, error: 'account_deactivated') if account_deactivated?(user)

                sync_identity_profile(identity, profile)
                issue_admin_session!(user)
                return redirect_to app_target_url(app_base, target_redirect), allow_other_host: true
              end

              existing_user = Spree.admin_user_class.find_by('LOWER(email) = ?', profile.email)
              if existing_user
                return redirect_to_app_login(app_base, error: 'account_deactivated') if account_deactivated?(existing_user)

                if Spree::Pos::OauthIdentity.for_provider('google').exists?(admin_user_id: existing_user.id)
                  return redirect_to_app_login(app_base, error: 'already_linked')
                end

                write_pending_cookie(
                  mode: 'link',
                  admin_user_id: existing_user.id,
                  sub: profile.sub,
                  email: profile.email,
                  name: profile.name,
                  given_name: profile.given_name,
                  family_name: profile.family_name,
                  avatar_url: profile.avatar_url,
                  redirect: target_redirect
                )
                return redirect_to "#{app_base}/login?google_action=link", allow_other_host: true
              end

              if Spree::Pos::PublicRegistration.enabled?
                write_pending_cookie(
                  mode: 'register',
                  sub: profile.sub,
                  email: profile.email,
                  name: profile.name,
                  given_name: profile.given_name,
                  family_name: profile.family_name,
                  avatar_url: profile.avatar_url,
                  redirect: target_redirect
                )
                return redirect_to "#{app_base}/register?google_action=register", allow_other_host: true
              end

              redirect_to_app_login(app_base, error: 'account_not_found')
            end

            def sync_identity_profile(identity, profile)
              updates = {}
              updates[:email] = profile.email if profile.email.present? && identity.email != profile.email
              updates[:name] = profile.name if profile.name.present? && identity.name != profile.name
              updates[:avatar_url] = profile.avatar_url if profile.avatar_url.present? && identity.avatar_url != profile.avatar_url
              identity.update(updates) if updates.any?
            end

            def issue_admin_session!(user)
              refresh_token = Spree::RefreshToken.create_for(
                user,
                audience: JWT_AUDIENCE_ADMIN,
                request_env: request_env_for_token
              )
              set_refresh_cookie(refresh_token)
            end

            def auth_response(user)
              {
                token: generate_jwt(user, audience: JWT_AUDIENCE_ADMIN),
                user: Spree.api.admin_admin_user_serializer.new(user, params: serializer_params).to_h
              }
            end

            def serializer_params
              {
                store: current_store,
                locale: current_locale,
                currency: current_currency,
                user: current_user,
                includes: []
              }
            end

            def request_env_for_token
              {
                ip_address: request.remote_ip,
                user_agent: request.user_agent&.truncate(255)
              }
            end

            def jwt_expiration
              Spree::Api::Config[:admin_jwt_expiration]
            end

            def issue_oauth_state(nonce:, app_base:, redirect:)
              Rails.application.message_verifier(OAUTH_STATE_PURPOSE).generate(
                { nonce: nonce, app_base: app_base, redirect: redirect },
                expires_in: OAUTH_STATE_EXPIRY
              )
            end

            def verify_oauth_state
              state = params[:state].to_s
              return nil if state.blank?

              payload = Rails.application.message_verifier(OAUTH_STATE_PURPOSE).verified(state)
              return nil unless payload.is_a?(Hash)

              nonce = oauth_nonce_from_cookie
              return nil if nonce.blank?
              return nil unless ActiveSupport::SecurityUtils.secure_compare(payload['nonce'].to_s, nonce)

              payload
            end

            def write_pending_cookie(payload)
              token = Rails.application.message_verifier(PENDING_PURPOSE).generate(
                payload,
                expires_in: PENDING_EXPIRY
              )
              cookies[PENDING_COOKIE_NAME] = base_cookie_attributes.merge(
                value: token,
                expires: PENDING_EXPIRY.from_now,
                path: PENDING_COOKIE_PATH,
                httponly: true
              )
            end

            def read_pending_cookie
              raw = cookies[PENDING_COOKIE_NAME].to_s
              return nil if raw.blank?

              payload = Rails.application.message_verifier(PENDING_PURPOSE).verified(raw)
              payload.is_a?(Hash) ? payload : nil
            end

            def clear_pending_cookie
              cookies.delete(PENDING_COOKIE_NAME, path: PENDING_COOKIE_PATH)
            end

            def default_app_base
              public_base = ENV['POS_PUBLIC_BASE_URL'].to_s.strip.chomp('/').presence
              "#{public_base || request.base_url}/pos"
            end

            def resolve_app_base
              if Rails.env.development? || Rails.env.test?
                referer_origin = extract_local_origin(request.referer)
                return referer_origin if referer_origin
              end

              default_app_base
            end

            def validated_app_base(candidate)
              value = candidate.to_s.strip.chomp('/')
              return nil if value.blank?
              return value if value == default_app_base
              return value if (Rails.env.development? || Rails.env.test?) && local_origin?(value)

              nil
            end

            def extract_local_origin(url_string)
              return nil if url_string.blank?

              uri = URI.parse(url_string)
              return nil unless %w[http https].include?(uri.scheme)
              return nil unless %w[localhost 127.0.0.1].include?(uri.host)

              origin = "#{uri.scheme}://#{uri.host}"
              origin = "#{origin}:#{uri.port}" if uri.port && ![80, 443].include?(uri.port)
              origin
            rescue URI::InvalidURIError
              nil
            end

            def local_origin?(url_string)
              extract_local_origin(url_string) == url_string
            end

            def sanitize_redirect(value)
              str = value.to_s
              return nil if str.blank? || str.length > 2048
              return nil unless str.start_with?('/') && !str.start_with?('//')
              return nil if str.include?('\\') || str.match?(/[\x00-\x1f\x7f]/)
              return nil if str.match?(%r{\A/(?:login|register|forgot-password)(?:/|\z)})

              str
            end

            def app_target_url(app_base, target_redirect)
              return "#{app_base}/" if target_redirect.blank? || target_redirect == '/'

              "#{app_base}#{target_redirect}"
            end

            def redirect_to_app_login(app_base, error:)
              query = URI.encode_www_form(google_error: error.to_s)
              redirect_to "#{app_base}/login?#{query}", allow_other_host: true
            end

            def resolve_country
              code = params[:country_code].to_s.strip.upcase.presence || 'VN'
              Spree::Country.by_iso(code) || (params[:country_code].blank? ? Spree::Store.default&.default_country : nil)
            end

            def split_name(payload)
              full = params[:full_name].to_s.strip
              if full.present?
                parts = full.split(/\s+/)
                return [parts.first, nil] if parts.length == 1

                return [parts[0..-2].join(' '), parts.last]
              end

              if payload['given_name'].present? || payload['family_name'].present?
                return [payload['given_name'], payload['family_name']]
              end

              name = payload['name'].to_s.strip
              return [nil, nil] if name.empty?

              parts = name.split(/\s+/)
              return [parts.first, nil] if parts.length == 1

              [parts[0..-2].join(' '), parts.last]
            end

            def store_attributes(store_name, email)
              default_store = Spree::Store.default
              {
                name: store_name,
                url: default_store&.url.presence || 'localhost',
                mail_from_address: ENV['SMTP_FROM_ADDRESS'].presence || default_store&.mail_from_address.presence || 'no-reply@parkviet.local',
                customer_support_email: default_store&.customer_support_email.presence || email
              }
            end

            def render_validation_errors(details, code: 'validation_error')
              first_message = details.values.flatten.first || 'Validation failed.'
              render_error(code: code, message: first_message, status: :unprocessable_content, details: details)
            end

            def no_store
              response.headers['Cache-Control'] = 'no-store'
              response.headers['Pragma'] = 'no-cache'
              response.headers['Referrer-Policy'] = 'no-referrer'
              response.headers['X-Content-Type-Options'] = 'nosniff'
            end
          end
        end
      end
    end
  end
end
