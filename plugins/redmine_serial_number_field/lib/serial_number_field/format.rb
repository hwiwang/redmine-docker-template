module SerialNumberField
  class Format < Redmine::FieldFormat::Base
    NAME = 'serial_number'

    add NAME
    self.searchable_supported = true
    self.customized_class_names = %w(Issue)
    self.form_partial = 'custom_fields/formats/serial_number'

    FORMAT_WRAPPER = /\{(.+?)\}/
    LIKE_ESCAPE_CHAR = '!'
    DATE_FORMATS = {
      yyyy: { strftime: '%Y',     financial_year: false, length: 4 },
      yy:   { strftime: '%y',     financial_year: false, length: 2 },
      YYYY: { strftime: '%Y',     financial_year: true,  length: 4 },
      YY:   { strftime: '%y',     financial_year: true,  length: 2 },
      ISO:  { strftime: '%Y%m%d', financial_year: false, length: 8 }
    }.freeze

    DYNAMIC_FORMATS = {
      'project_name' => ->(issue) { issue.project&.name.to_s },
      'project_id'   => ->(issue) { issue.project&.identifier.to_s },
      'tracker_name' => ->(issue) { issue.tracker&.name.to_s },
      'tracker_id'   => ->(issue) { issue.tracker_id.to_s }
    }.freeze

    PROJECT_SCOPE_TOKENS = %w(project_name project_id).freeze
    TRACKER_SCOPE_TOKENS = %w(tracker_name tracker_id).freeze

    def self.extract_tokens(pattern)
      pattern.to_s.scan(FORMAT_WRAPPER).map(&:first)
    end

    def self.rename_project_values!(project, old_name, new_name)
      custom_fields = IssueCustomField.where(field_format: NAME).select do |cf|
        extract_tokens(cf.regexp).include?('project_name')
      end
      return if custom_fields.empty?

      custom_fields.each do |cf|
        scope = CustomValue
                .joins('INNER JOIN issues ON issues.id = custom_values.customized_id')
                .joins('INNER JOIN trackers ON trackers.id = issues.tracker_id')
                .where(
                  custom_field_id: cf.id,
                  customized_type: 'Issue',
                  issues: { project_id: project.id }
                )
                .where.not(value: [nil, ''])
                .select(
                  'custom_values.id',
                  'custom_values.value',
                  'issues.tracker_id AS issue_tracker_id',
                  'trackers.name AS issue_tracker_name'
                )

        scope.find_in_batches(batch_size: 500) do |batch|
          batch.each do |cv|
            old_tokens = {
              'project_name' => old_name.to_s,
              'project_id'   => project.identifier.to_s,
              'tracker_name' => cv['issue_tracker_name'].to_s,
              'tracker_id'   => cv['issue_tracker_id'].to_s
            }
            new_tokens = old_tokens.merge('project_name' => new_name.to_s)
            updated_value = rewrite_serial_value(cf.regexp, cv.value, old_tokens, new_tokens)

            if updated_value && updated_value != cv.value
              CustomValue.where(id: cv.id).update_all(value: updated_value)
            end
          end
        end
      end
    end

    def self.rename_tracker_values!(tracker, old_name, new_name)
      custom_fields = IssueCustomField.where(field_format: NAME).select do |cf|
        extract_tokens(cf.regexp).include?('tracker_name')
      end
      return if custom_fields.empty?

      custom_fields.each do |cf|
        scope = CustomValue
                .joins('INNER JOIN issues ON issues.id = custom_values.customized_id')
                .joins('INNER JOIN projects ON projects.id = issues.project_id')
                .where(
                  custom_field_id: cf.id,
                  customized_type: 'Issue',
                  issues: { tracker_id: tracker.id }
                )
                .where.not(value: [nil, ''])
                .select(
                  'custom_values.id',
                  'custom_values.value',
                  'projects.name AS issue_project_name',
                  'projects.identifier AS issue_project_identifier'
                )

        scope.find_in_batches(batch_size: 500) do |batch|
          batch.each do |cv|
            old_tokens = {
              'project_name' => cv['issue_project_name'].to_s,
              'project_id'   => cv['issue_project_identifier'].to_s,
              'tracker_name' => old_name.to_s,
              'tracker_id'   => tracker.id.to_s
            }
            new_tokens = old_tokens.merge('tracker_name' => new_name.to_s)
            updated_value = rewrite_serial_value(cf.regexp, cv.value, old_tokens, new_tokens)

            if updated_value && updated_value != cv.value
              CustomValue.where(id: cv.id).update_all(value: updated_value)
            end
          end
        end
      end
    end

    # Rebuilds an existing serial value when a dynamic display name changes,
    # preserving historical date segments and numeric sequences verbatim.
    def self.rewrite_serial_value(pattern, old_value, old_tokens, new_tokens)
      pattern_str = pattern.to_s
      regex_parts = []
      template_parts = []
      capture_index = 0
      last_pos = 0

      pattern_str.scan(FORMAT_WRAPPER) do |match|
        match_data = Regexp.last_match
        literal = pattern_str[last_pos...match_data.begin(0)]
        unless literal.empty?
          regex_parts << Regexp.escape(literal)
          template_parts << [:literal, literal]
        end

        token = match[0]
        if DYNAMIC_FORMATS.key?(token)
          regex_parts << Regexp.escape(old_tokens.fetch(token))
          template_parts << [:literal, new_tokens.fetch(token)]
        elsif DATE_FORMATS.key?(token.to_sym)
          date_width = DATE_FORMATS[token.to_sym][:length]
          capture_index += 1
          regex_parts << "(\\d{#{date_width}})"
          template_parts << [:capture, capture_index]
        elsif token.match?(/\A0+\z/)
          capture_index += 1
          regex_parts << "(\\d{#{token.size},})"
          template_parts << [:capture, capture_index]
        else
          return nil
        end

        last_pos = match_data.end(0)
      end

      trailing = pattern_str[last_pos..]
      unless trailing.nil? || trailing.empty?
        regex_parts << Regexp.escape(trailing)
        template_parts << [:literal, trailing]
      end

      match_result = Regexp.new("\\A#{regex_parts.join}\\z").match(old_value.to_s)
      return nil unless match_result

      template_parts.map do |kind, val|
        kind == :literal ? val : match_result[val]
      end.join
    end

    def validate_custom_field(custom_field)
      value = custom_field.regexp.to_s
      errors = []

      errors << [:regexp, :end_must_numeric_format_in_serial_number] unless value =~ /\{0+\}\z/
      replace_format_value(custom_field) do |format_value|
        unless format_value =~ /\A0+\z/ || valid_placeholder?(format_value)
          errors << [:regexp, :invalid_format_in_serial_number]
        end
      end

      errors.uniq
    end

    def generate_value(custom_field, issue)
      datetime = (issue.created_on || Time.current).to_datetime
      max_seq = max_sequence_number(custom_field, issue, datetime)
      next_seq = max_seq ? max_seq + 1 : 1

      render_value(custom_field, issue, datetime, next_seq)
    end

    private

      def date_format_keys
        @date_format_keys ||= DATE_FORMATS.keys.map(&:to_s)
      end

      def valid_placeholder?(format_value)
        date_format_keys.include?(format_value) || DYNAMIC_FORMATS.key?(format_value)
      end

      def max_sequence_number(custom_field, issue, datetime)
        exact_matcher, flexible_matcher, like_pattern, uses_project_scope, uses_tracker_scope =
          build_pattern_parts(custom_field, issue, datetime)

        scope = custom_field.custom_values
                            .where(customized_type: 'Issue')
                            .where.not(value: [nil, ''])

        if uses_project_scope || uses_tracker_scope
          # Scope sequence continuity by stable project_id / tracker_id rather than display name.
          scope = scope.joins('INNER JOIN issues ON issues.id = custom_values.customized_id')
          scope = scope.where(issues: { project_id: issue.project_id }) if uses_project_scope && issue.project_id
          scope = scope.where(issues: { tracker_id: issue.tracker_id }) if uses_tracker_scope && issue.tracker_id
          scope = scope.where("custom_values.value LIKE ? ESCAPE '#{LIKE_ESCAPE_CHAR}'", like_pattern) if like_pattern.present? && like_pattern != '%'

          values = scope.pluck(:value)
          exact_max = values.reduce(nil) do |best, val|
            m = exact_matcher.match(val)
            next best unless m

            seq = m[:seq].to_i
            best.nil? || seq > best ? seq : best
          end
          flexible_max = values.reduce(nil) do |best, val|
            next best if exact_matcher.match?(val)

            m = flexible_matcher.match(val)
            next best unless m

            seq = m[:seq].to_i
            best.nil? || seq > best ? seq : best
          end

          [exact_max, flexible_max].compact.max
        else
          scope = scope.where("custom_values.value LIKE ? ESCAPE '#{LIKE_ESCAPE_CHAR}'", like_pattern) if like_pattern.present? && like_pattern != '%'
          val = scope.order(Arel.sql('LENGTH(custom_values.value) DESC, custom_values.value DESC'))
                     .pluck(:value)
                     .find { |v| exact_matcher.match?(v) }
          val ? exact_matcher.match(val)[:seq].to_i : nil
        end
      end

      def replace_format_value(custom_field)
        return unless block_given?

        custom_field.regexp.to_s.gsub(FORMAT_WRAPPER) do |_format_value_with_brace|
          yield(Regexp.last_match(1).dup)
        end
      end

      # Builds an exact matcher, a rename-tolerant flexible matcher (used inside
      # project_id/tracker_id-scoped queries), a SQL LIKE pre-filter, and scope flags.
      def build_pattern_parts(custom_field, issue, datetime)
        pattern = custom_field.regexp.to_s
        exact_parts = []
        flexible_parts = []
        like_parts = []
        uses_project_scope = false
        uses_tracker_scope = false
        last_pos = 0

        pattern.scan(FORMAT_WRAPPER) do |match|
          match_data = Regexp.last_match
          literal = pattern[last_pos...match_data.begin(0)]
          unless literal.empty?
            exact_parts << Regexp.escape(literal)
            flexible_parts << Regexp.escape(literal)
            like_parts << ActiveRecord::Base.sanitize_sql_like(literal, LIKE_ESCAPE_CHAR)
          end

          format_value = match[0]
          if date_format_keys.include?(format_value)
            date_val = generate_date_value(format_value, datetime)
            escaped_date = Regexp.escape(date_val)
            exact_parts << escaped_date
            flexible_parts << escaped_date
            like_parts << ActiveRecord::Base.sanitize_sql_like(date_val, LIKE_ESCAPE_CHAR)
          elsif DYNAMIC_FORMATS.key?(format_value)
            uses_project_scope = true if PROJECT_SCOPE_TOKENS.include?(format_value)
            uses_tracker_scope = true if TRACKER_SCOPE_TOKENS.include?(format_value)
            dynamic_val = DYNAMIC_FORMATS[format_value].call(issue)
            exact_parts << Regexp.escape(dynamic_val)
            flexible_parts << (format_value == 'tracker_id' ? '\d+' : '.*?')
            like_parts << '%'
          else
            is_trailing = (match_data.end(0) == pattern.length)
            num_regex = is_trailing ? "(?<seq>\\d{#{format_value.size},})" : "\\d{#{format_value.size}}"
            exact_parts << num_regex
            flexible_parts << num_regex
            like_parts << '%'
          end

          last_pos = match_data.end(0)
        end

        trailing = pattern[last_pos..]
        unless trailing.nil? || trailing.empty?
          exact_parts << Regexp.escape(trailing)
          flexible_parts << Regexp.escape(trailing)
          like_parts << ActiveRecord::Base.sanitize_sql_like(trailing, LIKE_ESCAPE_CHAR)
        end

        [
          Regexp.new("\\A#{exact_parts.join}\\z"),
          Regexp.new("\\A#{flexible_parts.join}\\z"),
          like_parts.join.gsub(/%+/, '%'),
          uses_project_scope,
          uses_tracker_scope
        ]
      end

      def render_value(custom_field, issue, datetime, seq_number)
        replace_format_value(custom_field) do |format_value|
          if date_format_keys.include?(format_value)
            generate_date_value(format_value, datetime)
          elsif DYNAMIC_FORMATS.key?(format_value)
            DYNAMIC_FORMATS[format_value].call(issue)
          else
            seq_number.to_s.rjust(format_value.size, '0')
          end
        end
      end

      # e.g. '2015' (financial_year uses Japanese fiscal year starting April 1)
      def generate_date_value(format_value, datetime)
        parse_conf = DATE_FORMATS[format_value.to_sym]
        target_date =
          if parse_conf[:financial_year]
            fy_year = datetime.month < 4 ? datetime.year - 1 : datetime.year
            Date.new(fy_year, 4, 1)
          else
            datetime
          end

        target_date.strftime(parse_conf[:strftime])
      end
  end
end
