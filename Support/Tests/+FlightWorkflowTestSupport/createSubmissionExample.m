function example = createSubmissionExample(options)
%CREATESUBMISSIONEXAMPLE Create synthetic setup/practice data, never flight proof.
% The default Advanced case uses the same canonical recording/draft workflow
% as Regular and Micro. No mission is selected and export remains blocked
% until two genuine environment-specific flights and a report are supplied.
arguments
    options.Class (1,1) string {mustBeMember(options.Class,["Regular","Advanced","Micro"])} = "Advanced"
    options.Variant (1,1) string {mustBeMember(options.Variant,["Practice","CurrentInputs"])} = "Practice"
end
if options.Variant=="CurrentInputs" && options.Class~="Micro"
    error('SubmissionExample:InvalidVariant','CurrentInputs is available only for the Micro comparison.');
end
example = FlightWorkflowTestSupport.createStaticSubmissionExample(options.Class,options.Variant);
if nargout==0, clear example; end
end
