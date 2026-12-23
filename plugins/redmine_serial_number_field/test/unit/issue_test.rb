require File.expand_path('../../test_helper', __FILE__)

class SerialNumberField::IssueTest < ActiveSupport::TestCase
  include Redmine::I18n

  def setup
    set_language_if_valid 'en'
    @default_custom_field = create_default_serial_number_field
  end

  def teardown
    User.current = nil
  end

  def test_create_with_changed_serial_number_halfway
    issue = Issue.new(:project_id => 1, :tracker_id => 1, :author_id => 3, :subject => 'test_create_1')
    assert issue.save
    assert_added_serial_number(issue.id, 'MCC-0001', @default_custom_field)

    # changed regexp(forced)
    @default_custom_field.update(regexp: 'ABC-{0001}')

    issue = Issue.new(:project_id => 1, :tracker_id => 3, :author_id => 3, :subject => 'test_create_2')
    assert issue.save
    assert_added_serial_number(issue.id, 'MCC-0002', @default_custom_field)
  end

end
