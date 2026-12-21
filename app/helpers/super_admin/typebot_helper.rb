module SuperAdmin::TypebotHelper
  # Typebot is its own app; the link opens its builder, which signs the Super Admin in through Chatwoot.
  def typebot_nav_items
    return [] unless ActiveModel::Type::Boolean.new.cast(GlobalConfig.get_value('ENABLE_TYPEBOT_INTEGRATION'))

    builder_url = GlobalConfig.get_value('TYPEBOT_BUILDER_URL')
    return [] if builder_url.blank?

    [{ label: t('super_admin.navigation.typebot'), url: builder_url, icon: 'i-lucide-workflow', external: true,
       group: t('super_admin.navigation.groups.manage') }]
  end
end
