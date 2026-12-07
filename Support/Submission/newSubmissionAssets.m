function assets = newSubmissionAssets
%NEWSUBMISSIONASSETS Empty receipts for explicitly selected submission assets.
assets=struct('Mission01SHA256',"",'Mission02SHA256',"", ...
    'Mission01Source',"",'Mission02Source',"",'ReportFile',"",'ReportSHA256',"");
end
