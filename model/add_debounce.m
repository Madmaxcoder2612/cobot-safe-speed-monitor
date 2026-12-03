% add_debounce.m
% Creates model version 2 (sls_monitor_v2.slx) from the saved sls_monitor.slx:
%   - a fault (channel difference > DIFF_MAX) or a limit violation (max speed > V_LIM)
%     must last N_DEB consecutive samples (20 samples = 20 ms) before it latches
%   - the stopping distance block uses a reaction time of 0.12 s instead of 0.10 s
%     (0.10 s assumed + 0.02 s debounce)
% Version 1 (sls_monitor.slx) is not changed.
% Run with the current folder set to the 'model' folder. Save sls_monitor first (Ctrl+S).

src = 'sls_monitor';
dst = 'sls_monitor_v2';
assert(exist([src '.slx'],'file')==4, '%s.slx not found in the current folder.', src);
if bdIsLoaded(dst), close_system(dst,0); end
copyfile([src '.slx'], [dst '.slx']);
load_system(dst);

rt = sfroot;
ch = rt.find('-isa','Stateflow.Chart','Path',[dst '/Chart']);
assert(~isempty(ch), 'Chart not found in %s', dst);

% new data: counters (local) and the debounce length (constant)
addData(ch,'cntF','Local','0');
addData(ch,'cntL','Local','0');
addData(ch,'N_DEB','Constant','20');

sN = ch.find('-isa','Stateflow.State','Name','Normal');
sW = ch.find('-isa','Stateflow.State','Name','Warning');
sS = ch.find('-isa','Stateflow.State','Name','SafeStop');
sF = ch.find('-isa','Stateflow.State','Name','Fault');
assert(~isempty(sN) && ~isempty(sW) && ~isempty(sS) && ~isempty(sF), 'A state is missing.');

dur = sprintf(['during:\n' ...
    'if abs(vA-vB) > DIFF_MAX, cntF = cntF + 1; else, cntF = 0; end\n' ...
    'if max(vA,vB) > V_LIM, cntL = cntL + 1; else, cntL = 0; end']);
sN.LabelString = sprintf('Normal\nentry: state = 0; stop_cmd = 0; cntF = 0; cntL = 0;\n%s', dur);
sW.LabelString = sprintf('Warning\nentry: state = 1; stop_cmd = 0;\n%s', dur);
sS.LabelString = sprintf('SafeStop\nentry: state = 2; stop_cmd = 1;\n%s', dur);

% rebuild all transitions
delete(ch.find('-isa','Stateflow.Transition'));
d = Stateflow.Transition(ch);
d.Destination = sN;
d.DestinationOClock = 0;
d.SourceEndPoint = [sN.Position(1)+sN.Position(3)/2, sN.Position(2)-40];

fault = 'cntF >= N_DEB';
nofl  = 'cntF < N_DEB';
lim   = 'cntL >= N_DEB';
nolim = 'cntL < N_DEB';
vmax  = 'max(vA,vB)';
rst   = ['hasChangedTo(reset,1) && ' vmax ' < V_STILL && abs(vA-vB) <= DIFF_MAX'];

add(ch, sN, sW, ['[' nofl ' && ' nolim ' && ' vmax ' > V_WARN]']);
add(ch, sW, sN, ['[' nofl ' && ' nolim ' && ' vmax ' <= V_WARN]']);
add(ch, sN, sS, ['[' lim ' && ' nofl ']']);
add(ch, sW, sS, ['[' lim ' && ' nofl ']']);
add(ch, sN, sF, ['[' fault ']']);
add(ch, sW, sF, ['[' fault ']']);
add(ch, sS, sF, ['[' fault ']']);
add(ch, sS, sN, ['[' rst ']']);
add(ch, sF, sN, ['[' rst ']']);

% stopping distance with reaction time 0.12 s (0.10 s + 20 ms debounce)
set_param([dst '/stopping_distance'],'Expr','u*0.12 + u^2/(2*6000)');

save_system(dst);
disp('Done: sls_monitor_v2.slx created and saved. Open it and check the chart.');

function addData(ch, name, scope, val)
    if ~isempty(ch.find('-isa','Stateflow.Data','Name',name)), return; end
    dd = Stateflow.Data(ch);
    dd.Name = name;
    dd.Scope = scope;
    dd.Props.InitialValue = val;
end

function add(ch, src, dst, label)
    t = Stateflow.Transition(ch);
    t.Source = src;
    t.Destination = dst;
    t.LabelString = label;
end
