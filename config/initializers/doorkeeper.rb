# Chatwoot is the OpenID Connect provider that signs Super Admins in to Typebot.
# See Typebot::OidcClient for the single registered client.
Doorkeeper.configure do
  orm :active_record

  # Only a signed-in Super Admin (MFA included) can authorize Typebot.
  resource_owner_authenticator do
    request.env['warden'].authenticate(scope: :super_admin) || begin
      store_location_for(:super_admin, request.fullpath)
      redirect_to new_super_admin_session_url
    end
  end

  grant_flows %w[authorization_code]
  default_scopes :openid
  optional_scopes :profile, :email
  enforce_configured_scopes
  force_pkce

  authorization_code_expires_in 1.minute
  access_token_expires_in 10.minutes

  # Typebot is the only client and is first-party, so there is no consent screen.
  skip_authorization { true }

  hash_application_secrets using: '::Doorkeeper::SecretStoring::BCrypt'
end
