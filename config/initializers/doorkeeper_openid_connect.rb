Doorkeeper::OpenidConnect.configure do
  issuer do |_resource_owner, _application, _request|
    ENV.fetch('TYPEBOT_OIDC_ISSUER') { ENV.fetch('FRONTEND_URL') }
  end

  # Base64 of an RSA private key in PEM format: `openssl genrsa 2048 | base64 -w0`
  signing_key do
    Base64.strict_decode64(ENV.fetch('TYPEBOT_OIDC_SIGNING_KEY'))
  end

  subject_types_supported [:public]

  resource_owner_from_access_token do |access_token|
    SuperAdmin.find_by(id: access_token.resource_owner_id)
  end

  auth_time_from_resource_owner(&:current_sign_in_at)

  reauthenticate_resource_owner do |resource_owner, return_to|
    sign_out(resource_owner)
    store_location_for(:super_admin, return_to)
    redirect_to new_super_admin_session_url
  end

  select_account_for_resource_owner do |resource_owner, return_to|
    sign_out(resource_owner)
    store_location_for(:super_admin, return_to)
    redirect_to new_super_admin_session_url
  end

  # Every Super Admin is the same identity in Typebot, so they share one workspace.
  subject do |_resource_owner, _application|
    Typebot::SharedIdentity::ID
  end

  claims do
    claim(:name, scope: :profile, response: [:id_token, :user_info]) { Typebot::SharedIdentity::NAME }
    claim(:email, scope: :email, response: [:id_token, :user_info]) { Typebot::SharedIdentity.email }
  end
end
