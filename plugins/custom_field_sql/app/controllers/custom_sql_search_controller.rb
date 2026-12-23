class CustomSqlSearchController < ApplicationController
  WRITE_SQL_KEYWORDS = /\b(insert|update|delete|drop|alter|truncate|replace|merge|grant|revoke|create|exec|execute)\b/i.freeze

  before_action :require_login
  before_action :find_custom_field
  before_action :authorize_custom_field_access

  def search
    issue_id = params[:issue_id].presence || 'null'
    project_id = params[:project_id].presence || 'null'
    term = params[:term].to_s

    raw_sql = @custom_field.sql.to_s
    unless read_only_sql?(raw_sql)
      render json: { error: 'Only read-only SELECT or WITH queries are allowed' }, status: :forbidden
      return
    end

    substitutions = params.as_json.transform_keys(&:to_sym).merge(
      issue_id: issue_id,
      project_id: project_id,
      term: term
    )
    sql = format(raw_sql, substitutions)

    dataset = execute_search_sql(sql)

    render json: dataset.map { |record|
      {
        'value' => record['value'],
        'label' => "#{record['value'].to_s.truncate(60)} (#{record['label'].to_s.truncate(60)})"
      }
    }
  end

  private

  def read_only_sql?(raw_sql)
    sql = raw_sql.to_s.dup
    loop do
      stripped = sql.sub(/\A(?:\s+|\/\*[\s\S]*?\*\/|--[^\n]*(?:\n|\z))+/, '')
      break if stripped == sql
      sql = stripped
    end

    return false unless sql.match?(/\A(?:select|with)\b/i)

    body = sql.sub(/;\s*\z/, '')
    return false if body.include?(';')
    return false if body.match?(WRITE_SQL_KEYWORDS)

    true
  end

  def find_custom_field
    @custom_field = CustomField.find(params[:custom_field_id])
  rescue ActiveRecord::RecordNotFound
    render_404
  end

  def authorize_custom_field_access
    if params[:project_id].present? && params[:project_id] != 'null'
      project = Project.find_by(id: params[:project_id])
      return render_404 unless project
      return render_403 unless User.current.allowed_to?(:view_issues, project)
    end
  end

  def execute_search_sql(sql)
    if @custom_field.db_config.blank?
      ActiveRecord::Base.connection.select_all(sql)
    else
      config = ActiveRecord::Base.configurations.configs_for(env_name: @custom_field.db_config, name: 'primary')
      if config&.adapter == 'sqlserver'
        sqlserver_search(config.configuration_hash, sql)
      else
        []
      end
    end
  end

  def sqlserver_search(c, sql)
    client = TinyTds::Client.new(
      username: c[:username],
      password: c[:password],
      host: c[:host],
      port: c[:port],
      timeout: 60_000,
      database: c[:database]
    )
    Rails.logger.info("TinyTds sql #{sql}")
    client.execute(sql).to_a
  rescue => e
    Rails.logger.error("TinyTds error #{e.message}")
    []
  end
end
