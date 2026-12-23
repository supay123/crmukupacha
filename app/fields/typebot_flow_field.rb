require 'administrate/field/base'

# Picks one of the published Typebot flows. Typebot being unreachable shows its error instead of an empty list.
class TypebotFlowField < Administrate::Field::Base
  def flows
    @flows ||= Typebot::Client.new.published_flows
  rescue Typebot::Client::Error => e
    @error = e.message
    []
  end

  def error
    flows
    @error
  end

  # A flow that was unpublished or deleted in Typebot still shows as the saved one.
  def flow_options
    return flows if data.blank? || flows.any? { |_name, id| id == data }

    flows + [[data, data]]
  end

  def to_s
    data.to_s
  end
end
