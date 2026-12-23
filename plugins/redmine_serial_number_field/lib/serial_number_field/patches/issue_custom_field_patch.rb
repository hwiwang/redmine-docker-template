module SerialNumberField
  module Patches
    module IssueCustomFieldPatch
      def validate_custom_field
        super

        if field_format == SerialNumberField::Format::NAME
          errors.delete(:regexp, :invalid)
        end
      end
    end
  end
end
