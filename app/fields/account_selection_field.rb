require 'administrate/field/base'

# Chooses several accounts at once; it reads and writes the `<attribute singular>_ids` of the association.
class AccountSelectionField < Administrate::Field::Base
  def self.permitted_attribute(attr, _options = nil)
    { "#{attr.to_s.singularize}_ids": [] }
  end

  def attribute_key
    self.class.permitted_attribute(attribute).keys.first
  end

  def account_options
    Account.order(:name).pluck(:name, :id)
  end

  def selected_ids
    data.map(&:id)
  end

  def to_s
    data.map(&:name).to_sentence
  end
end
