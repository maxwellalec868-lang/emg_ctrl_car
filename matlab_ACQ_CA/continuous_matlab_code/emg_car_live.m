function emg_car_live(portName, cal, cfg)
% Receive two raw channels and send one binary command on SAME serial port.
% Default dry run: E-STOP only, even when armed. Never run Python bridge too.
assert(cal.fs==cfg.fs && cal.n_channels==2 && cal.window==250, 'Expected two channels, 1 kHz, 250 ms.');
assert(isfield(cal,'dc_offset') && numel(cal.dc_offset)==2, 'Run new calibration.');
assert(all(isfinite([cal.dc_offset cal.rest_rms cal.mean_contr_rms cal.threshold])) && ...
    all(cal.mean_contr_rms > max(cal.rest_rms,cal.threshold)), 'Invalid calibration.');
assert(isequal(sort(cfg.channelOrder),[1 2]) && cfg.off<cfg.on && cfg.off>=0 && cfg.on<=1, 'Invalid mapping/thresholds.');
assert(any(serialportlist("available")==string(portName)), 'Uno port unavailable.');
if cfg.useOriginal
    assert(exist('control03b','file')==2, 'Original control03b.m not found.');
    clear control03b
end
if ~cfg.dryRun
    answer = input('Confirm wheels-off-ground/approved isolated setup. Type ENABLE: ','s');
    assert(strcmp(answer,'ENABLE'),'Live drive not enabled.');
end
if ~isfolder(cfg.logFolder), mkdir(cfg.logFolder); end
stamp=char(datetime('now','Format','yyyyMMdd_HHmmss_SSS'));
file=fullfile(cfg.logFolder,sprintf('%s_EMG_T%02d_%s.mat',regexprep(char(cfg.subject),'[^a-zA-Z0-9_-]','_'),cfg.trial,stamp));
p=serialport(portName,cfg.baud,'Timeout',0.1);
stopGuard=onCleanup(@() sendStop(p)); %#ok<NASGU>
pause(2); flush(p); sendStop(p);
clock=tic; lastSample=-Inf; lastUpdate=-Inf; lastLoop=0;
partial=''; dropUntilLF=true; latest=zeros(0,2); prev=[0 0]; active=[false false]; armed=false;
rawBlocks={}; timeBlocks={}; commandLog=zeros(0,12); statusLog={};
rawCount=0; rxBad=0; overflowSeen=false; fault='Waiting for samples';
fig=figure('Name','EMG → STM32 car','NumberTitle','off','Position',[100 100 780 490], ...
    'KeyPressFcn',@keyPress,'CloseRequestFcn',@closeRequest);
setappdata(fig,'armRequest',false); setappdata(fig,'stopRequest',false); setappdata(fig,'quit',false);
ax=axes(fig,'Position',[.1 .40 .85 .52]); hold(ax,'on'); grid(ax,'on');
a=animatedline(ax,'Color',[0 .45 .74],'LineWidth',1.5,'MaximumNumPoints',400);
b=animatedline(ax,'Color',[.85 .33 .1],'LineWidth',1.5,'MaximumNumPoints',400);
yline(ax,cfg.on,':'); yline(ax,cfg.off,'--'); ylim(ax,[-.05 1.05]); xlim(ax,[0 10]);
legend(ax,[a b],{'Left EMG','Right EMG'},'Location','northeast'); xlabel(ax,'Host time (s)'); ylabel(ax,'Normalized EMG');
stateText=uicontrol(fig,'Style','text','Units','normalized','Position',[.06 .26 .88 .10],'FontSize',11,'String','DISARMED');
uicontrol(fig,'Style','pushbutton','Units','normalized','Position',[.08 .12 .36 .10],'String','ARM (relax both muscles)','Callback',@(~,~)setappdata(fig,'armRequest',true));
uicontrol(fig,'Style','pushbutton','Units','normalized','Position',[.52 .12 .40 .10],'String','STOP / DISARM (Space)','Callback',@(~,~)setappdata(fig,'stopRequest',true));
uicontrol(fig,'Style','text','Units','normalized','Position',[.06 .02 .88 .08],'String','Settings fixed for this run. Close window or press Esc to stop.');
err=[];
try
    while isgraphics(fig) && ~getappdata(fig,'quit')
        now=toc(clock);
        % A stalled host must not resume motion automatically after receiver timeout.
        if now-lastLoop > 0.15
            armed=false; prev=[0 0]; active=[false false]; latest=zeros(0,2);
            fault='Host stalled; re-arm after fresh data'; flush(p); partial=''; dropUntilLF=true;
        end
        lastLoop=now;
        n=p.NumBytesAvailable;
        if n>0
            % A large backlog is old EMG, not evidence of fresh acquisition.
            if n>2200
                flush(p); partial=''; dropUntilLF=true; latest=zeros(0,2);
                armed=false; prev=[0 0]; active=[false false]; lastSample=-Inf;
                fault='Serial backlog; re-arm after fresh data';
            else
                bytes=read(p,n,'uint8');
                [batch,partial,dropUntilLF,status,bad]=parseBytes(bytes,partial,dropUntilLF);
                rxBad=rxBad+bad;
                if bad>0
                    armed=false; prev=[0 0]; active=[false false]; latest=zeros(0,2);
                    lastSample=-Inf; fault='Malformed serial data; re-arm after fresh data';
                end
                for j=1:numel(status)
                    statusLog(end+1,:)={now,status{j}}; %#ok<AGROW>
                    v=regexp(status{j},'overflow=(\d+)','tokens','once');
                    if ~isempty(v) && str2double(v{1})>0, overflowSeen=true; end
                    if contains(status{j},'ERROR') || contains(status{j},'READY')
                        armed=false; prev=[0 0]; active=[false false]; latest=zeros(0,2); lastSample=-Inf;
                    end
                end
                if ~isempty(batch)
                    rawBlocks{end+1,1}=uint16(batch); %#ok<AGROW>
                    timeBlocks{end+1,1}=repmat(now,size(batch,1),1); %#ok<AGROW>
                    rawCount=rawCount+size(batch,1);
                    lastSample=now;
                    latest=[latest; double(batch)/1023*5-2.5-cal.dc_offset]; %#ok<AGROW>
                    if size(latest,1)>cal.window, latest=latest(end-cal.window+1:end,:); end
                end
            end
        end
        if getappdata(fig,'stopRequest')
            armed=false; prev=[0 0]; active=[false false];
            setappdata(fig,'stopRequest',false); setappdata(fig,'armRequest',false);
            sendStop(p); fault='Manual stop';
        end
        if now-lastUpdate >= cfg.period
            lastUpdate=now;
            valid=size(latest,1)==cal.window && now-lastSample<=cfg.stale && ~overflowSeen;
            if ~valid
                armed=false; prev=[0 0]; active=[false false];
                if now-lastSample>cfg.stale, latest=zeros(0,2); end
                if overflowSeen, fault='Uno ring overflow: restart session'; else, fault='Waiting for fresh 250 ms window'; end
                u=[0 0]; r=[NaN NaN]; target=[0 0];
            else
                [u,r,target]=control03b_car(latest,cal.rest_rms,cal.mean_contr_rms,cal.threshold,cfg.sensitivity,cfg.alpha,cfg.baseline,prev);
                if cfg.useOriginal
                    % Optional external function: same call signature as user upload.
                    % Its internal implementation is NOT supplied/verified.
                    for ch=1:2
                        buf=struct('data',latest(:,ch),'ptr',size(latest,1)+1,'ptr_prev',1);
                        u(ch)=control03b(buf,cal.window,cal.threshold(ch),cal.rest_rms(ch),cal.mean_contr_rms(ch),ch,cfg.sensitivity(ch),cfg.alpha(ch),cfg.baseline(ch));
                    end
                end
                valid=all(isfinite(u)) && isreal(u) && numel(u)==2;
                if valid, u=min(1,max(0,u)); prev=u; else, u=[0 0]; prev=u; end
                fault='';
            end
            uLR=u(cfg.channelOrder);
            if getappdata(fig,'armRequest')
                % Require both unsmoothed and smoothed EMG to be quiet before arming.
                if valid && all(uLR<=cfg.off) && all(target<=cfg.off) && all(r<=cal.threshold.*cfg.sensitivity)
                    armed=true; active=[false false];
                else
                    armed=false; fault='Arm rejected: relax both muscles / check signals';
                end
                setappdata(fig,'armRequest',false);
            end
            [wanted,active,armed]=emg_car_command(uLR,active,armed,valid,cfg);
            actual=wanted;
            if cfg.dryRun, actual=uint8(16); end
            write(p,actual,'uint8');
            commandLog(end+1,:)=[now rawCount r uLR double(active) double(armed) double(valid) double(wanted) double(actual)]; %#ok<AGROW>
            addpoints(a,now,uLR(1)); addpoints(b,now,uLR(2)); xlim(ax,[max(0,now-10) max(10,now)]);
            if cfg.dryRun, mode='DRY RUN (STOP only)'; else, mode='LIVE'; end
            if armed, armLabel='ARMED'; else, armLabel='DISARMED'; end
            stateText.String=sprintf('%s | %s | requested 0x%02X / sent 0x%02X\n%s',mode,armLabel,wanted,actual,fault);
        end
        drawnow limitrate; pause(.005);
    end
catch ME
    err=ME;
end
sendStop(p);
if isgraphics(fig), delete(fig); end
raw_adc=vertcat(rawBlocks{:}); host_batch_time=vertcat(timeBlocks{:});
if isempty(err), errReport=''; else, errReport=getReport(err,'extended','hyperlinks','off'); end
columns={'host_s','received_samples','rms_A0_V','rms_A1_V','left_control','right_control','left_active','right_active','armed','valid','requested_byte','sent_byte'};
% Host time is arrival time, not ADC time. Firmware lacks sample sequence IDs.
save(file,'raw_adc','host_batch_time','commandLog','columns','statusLog','rxBad','overflowSeen','cal','cfg','errReport');
fprintf('Saved: %s\n',file);
if ~isempty(err), rethrow(err); end
end

function sendStop(p)
% Best effort; STM32 also times out when packets stop arriving.
try
    for j=1:3, write(p,uint8(16),'uint8'); pause(.015); end
catch
end
end

function keyPress(fig,event)
if strcmp(event.Key,'space'), setappdata(fig,'stopRequest',true); end
if strcmp(event.Key,'escape'), setappdata(fig,'stopRequest',true); setappdata(fig,'quit',true); end
end
function closeRequest(fig,~)
setappdata(fig,'stopRequest',true); setappdata(fig,'quit',true);
end

function [batch,partial,drop,status,bad]=parseBytes(bytes,partial,drop)
% Fixed-width CRLF rows; keep partial lines, ignore status messages.
text=[partial char(bytes(:).')];
if drop
    first=find(text==char(10),1);
    if isempty(first), batch=zeros(0,2); partial=''; status={}; bad=0; return; end
    text=text(first+1:end); drop=false;
end
rows=strsplit(text,char(10),'CollapseDelimiters',false);
partial=rows{end}; batch=zeros(numel(rows)-1,2); status={}; bad=0; k=0;
for i=1:numel(rows)-1
    line=strtrim(rows{i});
    if startsWith(line,'#'), status{end+1}=line; continue; end %#ok<AGROW>
    if isempty(regexp(line,'^\d{4} \d{4}$','once')), bad=bad+1; continue; end
    v=sscanf(line,'%d');
    if numel(v)==2 && all(v>=0 & v<=1023), k=k+1; batch(k,:)=v.'; else, bad=bad+1; end
end
batch=batch(1:k,:);
if numel(partial)>512, partial=''; drop=true; bad=bad+1; end
end
