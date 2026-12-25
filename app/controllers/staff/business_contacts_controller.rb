module Staff
  # Employees and administrators maintain the shared business directory.
  class BusinessContactsController < BaseController
    before_action :set_business_contact, only: %i[edit update destroy]

    def index
      authorize_staff BusinessContact
      @business_contacts = BusinessContact.active.order(:business_name)
    end

    def new
      @business_contact = BusinessContact.new
      authorize_staff @business_contact
    end

    def create
      @business_contact = BusinessContact.new(business_contact_params)
      authorize_staff @business_contact

      if @business_contact.save
        redirect_to staff_business_contacts_path, notice: "Business contact was successfully created."
      else
        render :new, status: :unprocessable_content
      end
    end

    def edit
    end

    def update
      if @business_contact.update(business_contact_params)
        redirect_to staff_business_contacts_path, notice: "Business contact was successfully updated."
      else
        render :edit, status: :unprocessable_content
      end
    end

    def destroy
      notice = if @business_contact.remove! == :archived
        "#{@business_contact.business_name} has call history, so it was archived instead of deleted."
      else
        "Business contact was successfully deleted."
      end
      redirect_to staff_business_contacts_path, notice: notice
    end

    private

    def set_business_contact
      @business_contact = BusinessContact.active.find(params[:id])
      authorize_staff @business_contact
    end

    # Call statistics (average hold time, last called) come from real calls,
    # so they are not editable here.
    def business_contact_params
      params.require(:business_contact).permit(:business_name, :phone_number, :category, :location)
    end
  end
end
