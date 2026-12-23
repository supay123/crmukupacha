module Typebot::Settings
  def self.enabled?
    ActiveModel::Type::Boolean.new.cast(GlobalConfig.get_value('ENABLE_TYPEBOT_INTEGRATION')) || false
  end
end
