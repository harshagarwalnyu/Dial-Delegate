module CallStatusTrackingPaths
  def path_to(page_name)
    case page_name
    when /^the call requests page$/
      "/call_requests"
    when /^the call request page for "(.*)"$/
      "/call_requests/#{CallRequest.find_by!(task_description: Regexp.last_match(1)).id}"
    else
      super
    end
  end
end

World(CallStatusTrackingPaths)
