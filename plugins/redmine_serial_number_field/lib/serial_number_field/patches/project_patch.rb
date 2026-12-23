module SerialNumberField
  module Patches
    module ProjectPatch
      extend ActiveSupport::Concern

      included do
        after_update :sync_serial_numbers_on_rename, if: :saved_change_to_name?
      end

      private

        def sync_serial_numbers_on_rename
          old_name, new_name = saved_change_to_name
          return if old_name.blank? || new_name.blank? || old_name == new_name

          SerialNumberField::Format.rename_project_values!(self, old_name, new_name)
        end
    end
  end
end
