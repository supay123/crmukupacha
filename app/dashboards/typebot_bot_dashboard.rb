require 'administrate/base_dashboard'

class TypebotBotDashboard < Administrate::BaseDashboard
  ATTRIBUTE_TYPES = {
    id: Field::Number,
    avatar_url: AvatarField,
    avatar: Field::ActiveStorage.with_options(
      destroy_url: proc do |_namespace, _resource, attachment|
        [:avatar_super_admin_typebot_bot, { attachment_id: attachment.id }]
      end
    ),
    name: Field::String,
    description: Field::String,
    typebot_id: TypebotFlowField,
    accessible_accounts: AccountSelectionField,
    assign_to_all_accounts: Field::Boolean,
    auto_assign_new_accounts: Field::Boolean,
    created_at: Field::DateTime,
    updated_at: Field::DateTime
  }.freeze

  COLLECTION_ATTRIBUTES = %i[
    id
    avatar_url
    name
    typebot_id
    accessible_accounts
  ].freeze

  SHOW_PAGE_ATTRIBUTES = %i[
    id
    avatar_url
    name
    description
    typebot_id
    accessible_accounts
    auto_assign_new_accounts
    created_at
  ].freeze

  FORM_ATTRIBUTES = %i[
    name
    avatar
    description
    typebot_id
    accessible_accounts
    assign_to_all_accounts
    auto_assign_new_accounts
  ].freeze

  COLLECTION_FILTERS = {}.freeze
end
