function result = validateSubmissionAssets(info,options)
%VALIDATESUBMISSIONASSETS Strict mission/report folders and immutable receipts.
% PDF validation is filename/existence/count only, never content interpretation.
arguments
    info (1,1) struct
    options.CheckFiles (1,1) logical = true
    options.Root (1,1) string = submissionProjectRoot
end
info=WorkflowSupportInternal.normalizeSubmissionInfo(info);
paths=submissionAssetPaths;
issues=strings(0,2);
expectedReport="";
try
    expectedReport=submissionIdentityName(info)+".pdf";
catch exception
    issues(end+1,:)=["EngineeringReport",string(exception.message)];
end
files=string({info.Flights.File});
if numel(files)~=2 || ~isequal(sort(files(:)),sort(paths.MissionFiles(:)))
    issues(end+1,:)=["Flights", ...
        "Select one file for each mission. Required: Mission01_SeaLevel.mat and Mission02_Competition.mat in Submission/Flight Data."];
end
for mission=1:2
    field=sprintf('Mission%02dSHA256',mission);
    if strlength(info.Assets.(field))==0
        issues(end+1,:)=["Flights.Mission"+compose('%02d',mission),"Select and confirm the flight for this mission."]; %#ok<AGROW>
    end
end
if info.Assets.ReportFile~=paths.ReportFolder+"/"+expectedReport || strlength(info.Assets.ReportSHA256)==0
    issues(end+1,:)=["EngineeringReport","Select the engineering report PDF: "+expectedReport];
end
if options.CheckFiles
    issues=[issues;checkFolder(options.Root,paths.FlightFolder,["Mission01_SeaLevel.mat","Mission02_Competition.mat"],"Flights")];
    if strlength(expectedReport)>0
        issues=[issues;checkFolder(options.Root,paths.ReportFolder,expectedReport,"EngineeringReport")];
    end
    runIDs=strings(0,1);
    for mission=1:2
        file=paths.MissionFiles(mission);
        try
            WorkflowSupportInternal.packageRelativeFile(options.Root,file);
            record=readSubmissionCandidate(fullfile(options.Root,file));
            runIDs(end+1,1)=string(record.RunID); %#ok<AGROW>
            submissionMissionEnvironment(mission,info.Competition.Event,record);
            entry=WorkflowSupportInternal.packageFileInfo(options.Root,file);
            if entry.SHA256~=info.Assets.(sprintf('Mission%02dSHA256',mission))
                issues(end+1,:)=[file,"Flight file changed or was not explicitly selected. Select and confirm it again."]; %#ok<AGROW>
            end
        catch exception
            issues(end+1,:)=[file,string(exception.message)]; %#ok<AGROW>
        end
    end
    if numel(runIDs)~=numel(unique(runIDs))
        issues(end+1,:)=["Flights","The two missions must use different recorded Run IDs."];
    end
    if strlength(expectedReport)>0
        file=paths.ReportFolder+"/"+expectedReport;
        try
            entry=WorkflowSupportInternal.packageFileInfo(options.Root,file);
            if entry.SHA256~=info.Assets.ReportSHA256
                issues(end+1,:)=["EngineeringReport","Report file changed or was not selected. Select it again."];
            end
        catch exception
            issues(end+1,:)=["EngineeringReport",string(exception.message)];
        end
    end
end
result=struct('Ready',isempty(issues),'Issues',array2table(issues,VariableNames={'Field','Message'}), ...
    'ExpectedReport',expectedReport,'ReportFile',paths.ReportFolder+"/"+expectedReport);
end

function issues=checkFolder(root,relative,required,field)
issues=strings(0,2);
try
    folder=WorkflowSupportInternal.submissionFolder(root,relative);
    entries=dir(folder); entries=entries(~ismember({entries.name},{'.','..'}));
    names=string({entries.name});
    missing=setdiff(required,names(~[entries.isdir]));
    extra=names(~ismember(names,required) | [entries.isdir]);
    if ~isempty(missing), issues(end+1,:)=[field,"Missing in "+relative+": "+join(missing,", ")+"."]; end
    if ~isempty(extra), issues(end+1,:)=[field,"Unexpected files/folders in "+relative+": "+join(extra,", ")+". Keep only "+join(required,", ")+"."]; end
catch exception
    issues(end+1,:)=[field,string(exception.message)];
end
end
