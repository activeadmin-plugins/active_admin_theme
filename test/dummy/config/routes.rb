Rails.application.routes.draw do
  ActiveAdmin.routes(self)
  get "login_preview", to: "login_preview#show"
  root to: redirect("/admin")
end
