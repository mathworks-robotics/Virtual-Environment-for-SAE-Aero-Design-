function name = submissionArchiveName(info, packagingDate)
%SUBMISSIONARCHIVENAME Safe local ZIP filename; does not modify team metadata.
% Example: East_Micro_301_TeamAlpha_Oct15.zip. Uses the local calendar date
% at preview/build time, with English month abbreviations in every locale.
% Existing submission ZIPs require explicit replacement approval.
arguments
    info (1,1) struct
    packagingDate (1,1) datetime = datetime('now')
end
identity=submissionIdentityName(info);
if isnat(packagingDate)
    error('Submission:InvalidPackagingDate','Packaging date must be a valid calendar date.');
end
months=["Jan","Feb","Mar","Apr","May","Jun","Jul","Aug","Sep","Oct","Nov","Dec"];
dateText=months(month(packagingDate))+compose("%02d",day(packagingDate));
name=identity+"_"+dateText+".zip";
end
