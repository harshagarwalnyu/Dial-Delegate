class BusinessContactsController < ApplicationController
  before_action :require_login

  def show
    @business_contact = BusinessContact.find(params[:id])
  end

  def index
    @business_contacts = BusinessContact.active
  end
end
