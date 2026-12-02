# frozen_string_literal: true

require 'spree/api/testing_support/v3/base'

RSpec.describe 'POS Google OAuth', type: :request do
  let(:client_id) { 'test-google-client-id.apps.googleusercontent.com' }
  let(:client_secret) { 'test-google-client-secret' }

  before do
    Spree::Api::V3::Admin::Pos::GoogleAuthController::LIMIT_STORE.clear
  end

  around do |example|
    saved = %w[GOOGLE_CLIENT_ID GOOGLE_CLIENT_SECRET GOOGLE_REDIRECT_URI PARKVIET_PUBLIC_REGISTRATION POS_PUBLIC_BASE_URL]
            .index_with { |k| ENV.fetch(k, nil) }
    example.run
  ensure
    saved.each do |key, value|
      if value.nil?
        ENV.delete(key)
      else
        ENV[key] = value
      end
    end
  end

  def enable_google!
    ENV['GOOGLE_CLIENT_ID'] = client_id
    ENV['GOOGLE_CLIENT_SECRET'] = client_secret
  end

  def start_google_flow(redirect: nil, referer: nil)
    params = {}
    params[:redirect] = redirect if redirect
    headers = {}
    headers['Referer'] = referer if referer

    get '/api/v3/admin/auth/google/start', params: params, headers: headers
    expect(response).to have_http_status(:found)
    location = URI.parse(response.headers['Location'])
    query = URI.decode_www_form(location.query).to_h
    query.fetch('state')
  end

  describe 'GET /api/v3/admin/auth/google' do
    it 'reports disabled when credentials are not configured' do
      ENV.delete('GOOGLE_CLIENT_ID')
      ENV.delete('GOOGLE_CLIENT_SECRET')

      get '/api/v3/admin/auth/google', as: :json

      expect(response).to have_http_status(:ok)
      expect(response.parsed_body.dig('data', 'enabled')).to be(false)
    end

    it 'reports enabled when client id and secret are configured' do
      enable_google!

      get '/api/v3/admin/auth/google', as: :json

      expect(response).to have_http_status(:ok)
      expect(response.parsed_body.dig('data', 'enabled')).to be(true)
    end
  end

  describe 'GET /api/v3/admin/auth/google/start' do
    it 'redirects to login with google_disabled when not configured' do
      ENV.delete('GOOGLE_CLIENT_ID')
      ENV.delete('GOOGLE_CLIENT_SECRET')

      get '/api/v3/admin/auth/google/start'

      expect(response).to have_http_status(:found)
      expect(response.headers['Location']).to end_with('/pos/login?google_error=google_disabled')
    end

    it 'redirects to Google authorization endpoint with signed state and nonce cookie' do
      enable_google!

      get '/api/v3/admin/auth/google/start', params: { redirect: '/pos' }, headers: { 'Referer' => 'http://localhost:5175/login' }

      expect(response).to have_http_status(:found)
      location = URI.parse(response.headers['Location'])
      expect(location.host).to eq('accounts.google.com')
      query = URI.decode_www_form(location.query).to_h
      expect(query['client_id']).to eq(client_id)
      expect(query['scope']).to eq('openid email profile')
      expect(query['state']).to be_present
      expect(response.headers['Set-Cookie']).to include('spree_admin_oauth_nonce')
    end
  end

  describe 'Google callback & flows' do
    before { enable_google! }

    let(:google_profile) do
      Spree::Pos::GoogleOauth::Profile.new(
        sub: 'google-sub-12345',
        email: 'owner@gmail.com',
        name: 'Nguyen Van An',
        given_name: 'Nguyen Van',
        family_name: 'An',
        avatar_url: 'https://lh3.googleusercontent.com/avatar.png'
      )
    end

    it 'rejects callback with invalid or missing state' do
      get '/api/v3/admin/auth/google/callback', params: { code: 'abc', state: 'tampered' }

      expect(response).to have_http_status(:found)
      expect(response.headers['Location']).to include('/pos/login?google_error=invalid_state')
    end

    it 'signs in directly when Google identity is already linked' do
      user = create(:admin_user, email: 'owner@gmail.com', password: 'password123')
      Spree::Pos::OauthIdentity.create!(
        admin_user: user,
        provider: 'google',
        uid: google_profile.sub,
        email: google_profile.email,
        linked_at: 1.day.ago
      )
      allow(Spree::Pos::GoogleOauth).to receive(:exchange_code).and_return(google_profile)

      state = start_google_flow(redirect: '/sell', referer: 'http://localhost:5175/login')
      get '/api/v3/admin/auth/google/callback', params: { code: 'valid-code', state: state }

      expect(response).to have_http_status(:found)
      expect(response.headers['Location']).to eq('http://localhost:5175/sell')
      expect(Array(response.headers['Set-Cookie']).join("\n")).to include('spree_admin_refresh_token')

      # Refresh cookie works with Spree's standard admin refresh endpoint
      post '/api/v3/admin/auth/refresh', as: :json
      expect(response).to have_http_status(:ok)
      expect(response.parsed_body.fetch('token')).to be_present
    end

    it 'prompts for password linking when a manual Gmail account already exists' do
      user = create(:admin_user, email: 'owner@gmail.com', password: 'secret-password')
      allow(Spree::Pos::GoogleOauth).to receive(:exchange_code).and_return(google_profile)

      state = start_google_flow(referer: 'http://localhost:5175/login')
      get '/api/v3/admin/auth/google/callback', params: { code: 'valid-code', state: state }

      expect(response).to have_http_status(:found)
      expect(response.headers['Location']).to eq('http://localhost:5175/login?google_action=link')

      # Pending endpoint returns the verified Google email without sensitive IDs
      get '/api/v3/admin/auth/google/pending', as: :json
      expect(response).to have_http_status(:ok)
      expect(response.parsed_body.dig('data', 'mode')).to eq('link')
      expect(response.parsed_body.dig('data', 'email')).to eq('owner@gmail.com')

      # Wrong password is rejected and does not link
      post '/api/v3/admin/auth/google/link', params: { password: 'wrong-password' }, as: :json
      expect(response).to have_http_status(:unauthorized)
      expect(response.parsed_body.dig('error', 'code')).to eq('invalid_password')
      expect(Spree::Pos::OauthIdentity.count).to eq(0)

      # Correct password links the account and issues a session
      post '/api/v3/admin/auth/google/link', params: { password: 'secret-password' }, as: :json
      expect(response).to have_http_status(:ok)
      expect(response.parsed_body.fetch('token')).to be_present
      expect(Array(response.headers['Set-Cookie']).join("\n")).to include('spree_admin_refresh_token')

      identity = Spree::Pos::OauthIdentity.find_by!(provider: 'google', uid: google_profile.sub)
      expect(identity.admin_user_id).to eq(user.id)
      expect(identity.email).to eq('owner@gmail.com')

      # Pending cookie was cleared
      get '/api/v3/admin/auth/google/pending', as: :json
      expect(response).to have_http_status(:not_found)
    end

    it 'refuses linking when the existing account is already linked to another Google sub' do
      user = create(:admin_user, email: 'owner@gmail.com', password: 'secret-password')
      Spree::Pos::OauthIdentity.create!(
        admin_user: user,
        provider: 'google',
        uid: 'other-google-sub',
        email: 'owner@gmail.com',
        linked_at: 1.day.ago
      )
      allow(Spree::Pos::GoogleOauth).to receive(:exchange_code).and_return(google_profile)

      state = start_google_flow
      get '/api/v3/admin/auth/google/callback', params: { code: 'valid-code', state: state }

      expect(response).to have_http_status(:found)
      expect(response.headers['Location']).to include('google_error=already_linked')
    end

    it 'redirects with account_not_found when no user exists and public registration is disabled' do
      ENV['PARKVIET_PUBLIC_REGISTRATION'] = 'false'
      allow(Spree::Pos::GoogleOauth).to receive(:exchange_code).and_return(google_profile)

      state = start_google_flow
      get '/api/v3/admin/auth/google/callback', params: { code: 'valid-code', state: state }

      expect(response).to have_http_status(:found)
      expect(response.headers['Location']).to include('google_error=account_not_found')
    end

    it 'allows completing store registration with Google when public registration is enabled' do
      ENV['PARKVIET_PUBLIC_REGISTRATION'] = 'true'
      allow(Spree::Pos::GoogleOauth).to receive(:exchange_code).and_return(google_profile)

      state = start_google_flow(referer: 'http://localhost:5175/register')
      get '/api/v3/admin/auth/google/callback', params: { code: 'valid-code', state: state }

      expect(response).to have_http_status(:found)
      expect(response.headers['Location']).to eq('http://localhost:5175/register?google_action=register')

      get '/api/v3/admin/auth/google/pending', as: :json
      expect(response).to have_http_status(:ok)
      expect(response.parsed_body.dig('data', 'mode')).to eq('register')
      expect(response.parsed_body.dig('data', 'email')).to eq('owner@gmail.com')

      post '/api/v3/admin/auth/google/register', params: {
        store_name: 'Quán Cà Phê Google',
        full_name: 'Nguyễn Văn An',
        country_code: 'VN'
      }, as: :json

      expect(response).to have_http_status(:created)
      expect(response.parsed_body.fetch('token')).to be_present
      expect(response.parsed_body.dig('store', 'name')).to eq('Quán Cà Phê Google')
      expect(Array(response.headers['Set-Cookie']).join("\n")).to include('spree_admin_refresh_token')

      user = Spree.admin_user_class.find_by!(email: 'owner@gmail.com')
      expect(user.password_digest).to be_nil
      expect(Spree::Pos::OauthIdentity.exists?(admin_user: user, provider: 'google', uid: google_profile.sub)).to be(true)
    end

    it 'blocks deactivated linked users' do
      user = create(:admin_user, email: 'owner@gmail.com', password: 'password123', deactivated_at: 1.hour.ago)
      Spree::Pos::OauthIdentity.create!(
        admin_user: user,
        provider: 'google',
        uid: google_profile.sub,
        email: google_profile.email,
        linked_at: 1.day.ago
      )
      allow(Spree::Pos::GoogleOauth).to receive(:exchange_code).and_return(google_profile)

      state = start_google_flow
      get '/api/v3/admin/auth/google/callback', params: { code: 'valid-code', state: state }

      expect(response).to have_http_status(:found)
      expect(response.headers['Location']).to include('google_error=account_deactivated')
    end
  end

  describe 'Spree::Pos::GoogleOauth.extract_profile_from_id_token' do
    before { enable_google! }

    it 'validates issuer, audience, expiry and email_verified' do
      valid_token = JWT.encode(
        {
          iss: 'https://accounts.google.com',
          aud: client_id,
          exp: 1.hour.from_now.to_i,
          sub: 'sub-999',
          email: 'User@Gmail.com',
          email_verified: true,
          name: 'Test User'
        },
        nil,
        'none'
      )

      profile = Spree::Pos::GoogleOauth.extract_profile_from_id_token(valid_token)
      expect(profile.sub).to eq('sub-999')
      expect(profile.email).to eq('user@gmail.com')
      expect(profile.name).to eq('Test User')

      unverified_token = JWT.encode(
        {
          iss: 'https://accounts.google.com',
          aud: client_id,
          exp: 1.hour.from_now.to_i,
          sub: 'sub-999',
          email: 'user@gmail.com',
          email_verified: false
        },
        nil,
        'none'
      )

      expect {
        Spree::Pos::GoogleOauth.extract_profile_from_id_token(unverified_token)
      }.to raise_error(Spree::Pos::GoogleOauth::Error) { |e| expect(e.code).to eq('email_not_verified') }
    end
  end
end
