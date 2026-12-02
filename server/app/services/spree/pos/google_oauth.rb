# frozen_string_literal: true

require 'json'
require 'net/http'
require 'uri'
require 'jwt'

module Spree
  module Pos
    # Minimal Google OAuth 2.0 / OIDC client using Ruby stdlib Net::HTTP.
    # Enabled automatically when GOOGLE_CLIENT_ID and GOOGLE_CLIENT_SECRET are set.
    module GoogleOauth
      AUTHORIZATION_ENDPOINT = 'https://accounts.google.com/o/oauth2/v2/auth'
      TOKEN_ENDPOINT = 'https://oauth2.googleapis.com/token'
      VALID_ISSUERS = %w[https://accounts.google.com accounts.google.com].freeze
      HTTP_TIMEOUT_SECONDS = 10

      Profile = Data.define(:sub, :email, :name, :given_name, :family_name, :avatar_url)

      class Error < StandardError
        attr_reader :code

        def initialize(code, message = nil)
          @code = code.to_s
          super(message || @code)
        end
      end

      module_function

      def client_id
        ENV['GOOGLE_CLIENT_ID'].to_s.strip.presence
      end

      def client_secret
        ENV['GOOGLE_CLIENT_SECRET'].to_s.strip.presence
      end

      def enabled?
        client_id.present? && client_secret.present?
      end

      def redirect_uri(request:)
        configured = ENV['GOOGLE_REDIRECT_URI'].to_s.strip.presence
        return configured if configured

        public_base = ENV['POS_PUBLIC_BASE_URL'].to_s.strip.chomp('/').presence
        base = public_base || request.base_url
        "#{base}/api/v3/admin/auth/google/callback"
      end

      def authorization_url(state:, redirect_uri:)
        uri = URI.parse(AUTHORIZATION_ENDPOINT)
        uri.query = URI.encode_www_form(
          client_id: client_id,
          redirect_uri: redirect_uri,
          response_type: 'code',
          scope: 'openid email profile',
          state: state,
          prompt: 'select_account',
          access_type: 'online'
        )
        uri.to_s
      end

      def exchange_code(code:, redirect_uri:)
        raise Error.new('google_disabled', 'Google login is not configured.') unless enabled?

        uri = URI.parse(TOKEN_ENDPOINT)
        http = Net::HTTP.new(uri.host, uri.port)
        http.use_ssl = true
        http.open_timeout = HTTP_TIMEOUT_SECONDS
        http.read_timeout = HTTP_TIMEOUT_SECONDS

        request = Net::HTTP::Post.new(uri.request_uri)
        request['Accept'] = 'application/json'
        request.set_form_data(
          code: code.to_s,
          client_id: client_id,
          client_secret: client_secret,
          redirect_uri: redirect_uri,
          grant_type: 'authorization_code'
        )

        response = http.request(request)
        unless response.is_a?(Net::HTTPSuccess)
          raise Error.new('token_exchange_failed', "Google token exchange failed (#{response.code}).")
        end

        body = JSON.parse(response.body)
        id_token = body['id_token'].to_s
        raise Error.new('token_exchange_failed', 'Google response missing id_token.') if id_token.empty?

        extract_profile_from_id_token(id_token)
      rescue JSON::ParserError, SocketError, Timeout::Error, Errno::ECONNREFUSED, OpenSSL::SSL::SSLError => e
        raise Error.new('token_exchange_failed', "Google OAuth request failed: #{e.message}")
      end

      # Per OpenID Connect Core 3.1.3.7, when the ID Token is received directly
      # from Google's TLS token endpoint using our client_secret, verifying
      # issuer, audience, and expiration is sufficient without an extra JWKS fetch.
      def extract_profile_from_id_token(id_token)
        payload, = JWT.decode(id_token, nil, false)
        raise Error.new('invalid_id_token', 'Invalid Google ID token.') unless payload.is_a?(Hash)

        unless VALID_ISSUERS.include?(payload['iss'].to_s)
          raise Error.new('invalid_id_token', 'Invalid Google token issuer.')
        end

        unless ActiveSupport::SecurityUtils.secure_compare(payload['aud'].to_s, client_id.to_s)
          raise Error.new('invalid_id_token', 'Google token audience mismatch.')
        end

        exp = payload['exp'].to_i
        raise Error.new('invalid_id_token', 'Google token expired.') if exp <= Time.now.to_i

        sub = payload['sub'].to_s.strip
        email = payload['email'].to_s.strip.downcase
        raise Error.new('invalid_id_token', 'Google token missing subject or email.') if sub.empty? || email.empty?

        verified = ActiveModel::Type::Boolean.new.cast(payload['email_verified'])
        unless verified
          raise Error.new('email_not_verified', 'Your Google email address is not verified.')
        end

        Profile.new(
          sub: sub,
          email: email,
          name: payload['name'].to_s.strip.presence,
          given_name: payload['given_name'].to_s.strip.presence,
          family_name: payload['family_name'].to_s.strip.presence,
          avatar_url: payload['picture'].to_s.strip.presence
        )
      rescue JWT::DecodeError => e
        raise Error.new('invalid_id_token', "Malformed Google ID token: #{e.message}")
      end
    end
  end
end
