Rails.application.routes.draw do
  get 'custom_sql_search/search', to: 'custom_sql_search#search'
end
