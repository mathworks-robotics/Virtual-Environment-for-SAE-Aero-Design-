function identity = configurationSourceIdentity(root, files)
% Validation identity, distinct from the exact-byte packaging manifest.
% Read saved MATLAB code without executing it or opening/rewriting documents.
% Live Editor outputs and rich-text layout do not describe the aircraft.
files = string(files(:));
kinds = strings(size(files)); hashes = strings(size(files));
documents = matlab.desktop.editor.getAll;
for index = 1:numel(files)
    files(index) = WorkflowSupportInternal.configurationSourceFile(root,files(index));
    absolute = fullfile(root,files(index));
    [~,~,extension] = fileparts(files(index));
    isCode = ismember(lower(extension),[".mlx",".m"]);
    if isCode
        if strcmpi(extension,'.mlx')
            model = matlab.internal.livecode.FileModel.fromFile(char(absolute));
            code = model.Code;
        else
            code = fileread(absolute);
        end
        code = normalizeCode(code);
        kinds(index) = "MATLABCode-v1";
        hashes(index) = hashCode(code);
    else
        info = WorkflowSupportInternal.packageFileInfo(root,files(index));
        kinds(index) = "FileBytes-v1";
        hashes(index) = info.SHA256;
    end
    for docIndex = 1:numel(documents)
        doc = documents(docIndex);
        if doc.Modified && strcmpi(string(doc.Filename),absolute)
            if ~isCode || ~strcmp(normalizeCode(doc.Text),code)
                error('AircraftConfiguration:UnsavedSource', ...
                    ['Save changed setup/validation code or input values, then rerun ' ...
                    'setup and validation: %s'],absolute);
            end
            % Output/layout-only or parser-verified blank-line changes need
            % no save for validation. Never save/discard user edits here.
        end
    end
end
identity = table(files,kinds,hashes,VariableNames={'Path','Kind','SHA256'});
end

function code = normalizeCode(code)
code = strrep(char(code),sprintf('\r\n'),newline);
candidate = regexprep(code,'(?m)^[ \t]*\n','');
if strcmp(code,candidate), return; end
% Blank lines can affect MATLAB continuation syntax. Only remove them when
% both parses succeed and the reconstructed syntax trees are identical.
% Retain all other whitespace, comments, literals and code conservatively.
originalTree = mtree(code,'-string');
candidateTree = mtree(candidate,'-string');
if ~anykind(originalTree,'ERR') && ~anykind(candidateTree,'ERR') && ...
        strcmp(tree2str(originalTree),tree2str(candidateTree))
    code = candidate;
end
end

function hash = hashCode(code)
digest = WorkflowSupportInternal.Sha256;
digest.update(unicode2native(code,'UTF-8'));
hash = lower(string(reshape(dec2hex(typecast(digest.digest(),'uint8'),2)',1,[])));
end
