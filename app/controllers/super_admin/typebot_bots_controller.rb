class SuperAdmin::TypebotBotsController < SuperAdmin::ApplicationController
  def destroy_avatar
    requested_resource.avatar.purge
    redirect_back(fallback_location: super_admin_typebot_bots_path)
  end

  def scoped_resource
    resource_class.with_attached_avatar
  end
end
