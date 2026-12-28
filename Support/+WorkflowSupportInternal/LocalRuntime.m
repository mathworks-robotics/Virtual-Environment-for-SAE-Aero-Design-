classdef LocalRuntime
    % Local workflow services. Windows uses its existing .NET runtime, not JVM.
    % Other platforms retain the established Java behavior pending verification.
    methods (Static)
        function path=canonicalPath(path,errorID)
            if nargin<2, errorID='ProjectPackage:RedirectedPath'; end
            path=char(path);
            if ispc
                path=string(System.IO.Path.GetFullPath(path));
                % Match canonical directory identity with or without a trailing
                % separator, while preserving drive and network share roots.
                root=string(System.IO.Path.GetPathRoot(char(path)));
                while strlength(path)>strlength(root) && endsWith(path,filesep)
                    path=extractBefore(path,strlength(path));
                end
                % Check every existing ancestor, including files and junctions.
                % GetFullPath alone is lexical and must not be a link check.
                parent=path;
                while strlength(parent)>0
                    try
                        attributes=System.IO.File.GetAttributes(char(parent));
                        linked=attributes.HasFlag(System.IO.FileAttributes.ReparsePoint);
                    catch failure
                        if isa(failure,'NET.NetException') && ...
                                (isa(failure.ExceptionObject,'System.IO.FileNotFoundException') || ...
                                isa(failure.ExceptionObject,'System.IO.DirectoryNotFoundException'))
                            linked=false; % Nonexistent output; check its ancestors.
                        else
                            rethrow(failure); % Never bypass permission/IO errors.
                        end
                    end
                    if linked, error(errorID,'Linked or redirected paths are not allowed: %s',path); end
                    next=string(fileparts(parent));
                    if next==parent, break; end
                    parent=next;
                end
            else
                path=string(java.io.File(path).getCanonicalPath);
            end
        end

        function path=realPath(path,errorID)
            if nargin<2, errorID='ProjectPackage:RedirectedPath'; end
            if ispc
                path=WorkflowSupportInternal.LocalRuntime.canonicalPath(path,errorID);
                assert(isfile(path)||isfolder(path),'WorkflowRuntime:MissingPath','Path does not exist: %s',path);
            else
                path=string(java.io.File(char(path)).toPath.toRealPath(javaArray('java.nio.file.LinkOption',0)));
            end
        end

        function result=isAbsolute(path)
            if ispc
                result=~isempty(regexp(char(path),'^(?:[A-Za-z]:[\\/]|[\\/]{2}[^\\/]+[\\/][^\\/]+)','once'));
            else
                result=java.io.File(char(path)).isAbsolute;
            end
        end

        function id=uuid
            if ispc, id=lower(string(System.Guid.NewGuid.ToString));
            else, id=string(java.util.UUID.randomUUID); end
        end

        function moveNew(source,target)
            source=WorkflowSupportInternal.LocalRuntime.canonicalPath(source);
            target=WorkflowSupportInternal.LocalRuntime.canonicalPath(target);
            if ispc
                % File.Move's two-argument overload refuses an existing target.
                System.IO.File.Move(char(source),char(target));
            else
                java.nio.file.Files.move(java.io.File(char(source)).toPath, ...
                    java.io.File(char(target)).toPath,javaArray('java.nio.file.CopyOption',0));
            end
        end

        function created=mkdirNew(path)
            path=WorkflowSupportInternal.LocalRuntime.canonicalPath(path);
            [ok,~,messageID]=mkdir(path);
            created=ok && isempty(messageID);
        end

        function acquired=createLock(path)
            path=WorkflowSupportInternal.LocalRuntime.canonicalPath(path);
            acquired=false;
            if isfile(path)||isfolder(path), return; end
            if ispc
                try
                    stream=System.IO.File.Open(char(path),System.IO.FileMode.CreateNew, ...
                        System.IO.FileAccess.Write,System.IO.FileShare.None);
                catch failure
                    if isfile(path)||isfolder(path), return; end
                    rethrow(failure);
                end
                stream.Dispose;
                acquired=true;
            else
                acquired=java.io.File(char(path)).createNewFile;
            end
        end

        function name=basename(path)
            [~,stem,extension]=fileparts(path);
            name=string(stem)+string(extension);
        end

        function entries=archiveEntries(file)
            if ispc
                NET.addAssembly('System.IO.Compression.FileSystem');
                archive=System.IO.Compression.ZipFile.OpenRead(char(file));
                closer=onCleanup(@()archive.Dispose);
                entries=strings(0,1);
                for k=0:archive.Entries.Count-1
                    entry=archive.Entries.Item(k);
                    if strlength(string(entry.Name))>0, entries(end+1,1)=string(entry.FullName); end %#ok<AGROW>
                end
            else
                archive=java.util.zip.ZipFile(char(file));
                closer=onCleanup(@()archive.close);
                iterator=archive.entries;
                entries=strings(0,1);
                while iterator.hasMoreElements
                    entry=iterator.nextElement;
                    if ~entry.isDirectory, entries(end+1,1)=string(entry.getName); end %#ok<AGROW>
                end
            end
        end

        function addArchiveFolders(file,folders)
            folders=string(folders); folders=folders(:);
            if isempty(folders), return; end
            assert(numel(unique(lower(folders)))==numel(folders) && ...
                ~any(contains(folders,["..",":","\"])) && ...
                ~any(startsWith(folders,"/") | endsWith(folders,"/") | strlength(folders)==0), ...
                'WorkflowRuntime:ArchiveFolder','Archive folders must be unique relative paths.');
            if ispc
                NET.addAssembly('System.IO.Compression.FileSystem');
                archive=System.IO.Compression.ZipFile.Open(char(file), ...
                    System.IO.Compression.ZipArchiveMode.Update);
                closer=onCleanup(@()archive.Dispose);
                for k=1:numel(folders)
                    name=char(folders(k)+"/");
                    if isempty(archive.GetEntry(name)), archive.CreateEntry(name); end
                end
            else
                uri=java.net.URI(['jar:' char(java.io.File(char(file)).toURI.toString)]);
                archive=java.nio.file.FileSystems.newFileSystem(uri,java.util.HashMap);
                closer=onCleanup(@()archive.close);
                for k=1:numel(folders)
                    target=archive.getPath(char("/"+folders(k)),javaArray('java.lang.String',0));
                    java.nio.file.Files.createDirectories(target, ...
                        javaArray('java.nio.file.attribute.FileAttribute',0));
                end
            end
        end

        function entries=archiveFolders(file)
            entries=strings(0,1);
            if ispc
                NET.addAssembly('System.IO.Compression.FileSystem');
                archive=System.IO.Compression.ZipFile.OpenRead(char(file));
                closer=onCleanup(@()archive.Dispose);
                for k=0:archive.Entries.Count-1
                    entry=archive.Entries.Item(k);
                    if strlength(string(entry.Name))==0
                        entries(end+1,1)=string(entry.FullName); %#ok<AGROW>
                    end
                end
            else
                archive=java.util.zip.ZipFile(char(file));
                closer=onCleanup(@()archive.close);
                iterator=archive.entries;
                while iterator.hasMoreElements
                    entry=iterator.nextElement;
                    if entry.isDirectory, entries(end+1,1)=string(entry.getName); end %#ok<AGROW>
                end
            end
        end

        function text=archiveText(file,name)
            if ispc
                NET.addAssembly('System.IO.Compression.FileSystem');
                archive=System.IO.Compression.ZipFile.OpenRead(char(file));
                closer=onCleanup(@()archive.Dispose);
                entry=archive.GetEntry(char(name));
                assert(~isempty(entry),'WorkflowRuntime:MissingEntry','Archive entry missing: %s',name);
                reader=System.IO.StreamReader(entry.Open,System.Text.Encoding.UTF8);
                closeReader=onCleanup(@()reader.Dispose);
                text=char(reader.ReadToEnd);
            else
                archive=java.util.zip.ZipFile(char(file));
                closer=onCleanup(@()archive.close);
                scanner=java.util.Scanner(archive.getInputStream(archive.getEntry(char(name))),'UTF-8');
                closeReader=onCleanup(@()scanner.close);
                scanner.useDelimiter('\A');
                text=''; if scanner.hasNext, text=char(scanner.next); end
            end
        end

        function result=hasDesktop
            result=desktop('-inuse');
        end

        function setModifiedEpoch(file,milliseconds)
            if ispc
                epoch=System.DateTime(1970,1,1,0,0,0,System.DateTimeKind.Utc);
                System.IO.File.SetLastWriteTimeUtc(char(file),epoch.AddMilliseconds(milliseconds));
            else
                assert(java.io.File(char(file)).setLastModified(milliseconds));
            end
        end
    end
end
