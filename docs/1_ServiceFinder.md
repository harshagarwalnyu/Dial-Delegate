# Feature: Service Finder

## User Story 1
As an authenticated user, 
I want to describe a company or service and its location 
So that I can request a call without knowing its phone number
- **Happy path:** Given I enter a company or service name and location, when I search, then the system returns matching businesses that meet those criteria.
- **Happy path:** Given matching businesses are found, when the results are displayed, then each result includes enough information to identify the business, including its name and location.
- **Sad path:** Given I submit a search without a company or service description, when I search, then the system displays a validation message and does not run the search.
- **Edge path:** Given my search returns no businesses for the specified location, when results are displayed, then the system indicates that no matches were found and lets me revise the search.


## User Story 2
As an authenticated user, 
I want to review matching businesses and their contact details
So that I can identify the intended recipient.
- **Happy path:** Given the search returns one or more businesses, when I view the results, then each result displays its business name, location, and available phone number.
- **Happy path:** Given multiple businesses match my search, when I review the results, then I can distinguish and select an individual business.
- **Sad path:** Given a matching business has no available phone number, when I view its result, then the system identifies the missing contact detail and does not allow me to select it for calling.
- **Edge path:** Given multiple results have the same or similar names, when I review them, then their distinguishing details, such as location or phone number, are displayed.


## User Story 3
As an authenticated user, 
I want to confirm or correct the selected business before the call 
So that the agent contacts the right place.
- **Happy path:** Given I select a business with a valid phone number, when I confirm it, then the call request is associated with that business and its displayed phone number.
- **Happy path:** Given I selected the wrong business, when I return to the results and select another business, then the updated selection is shown before I confirm the call.
- **Sad path:** Given the selected business has no valid phone number, when I try to confirm it, then the system explains the issue and does not start the call.
- **Edge path:** Given I do not confirm the selected business or cancel the request, then the call does not start.

# MVC Components
- Models: A Business model with attributes such as name, phone number, category, and location. A search may use the user’s company or service description and location to find matching businesses.
- Views: A search form for entering a company or service and location, a results view showing matching business names and contact details, and a confirmation view where the user can verify or correct the selected business before the call.
- Controllers: A BusinessesController with actions to display the search form, find matching businesses, show the results, and confirm or change the selected business. Ensure only businesses with usable phone numbers can be confirmed for calling.