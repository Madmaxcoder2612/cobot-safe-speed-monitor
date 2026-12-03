% run_fault_tests.m
% Phase 2: noise and fault-injection scenarios F1 to F7 (see DESIGN.md, Phase 2).
% Runs the model 'sls_monitor' with damaged input signals and classifies each result as
%   Correct (no alarm) / False alarm / Detected / Missed.
% These are findings, not pass/fail: a "Missed" or "False alarm" documents a limit of the model.
% Run with the current folder set to the 'tests' folder. Needs the model from build_top_level.m.

mdl = 'sls_monitor';
if exist('MODEL_UNDER_TEST','var'), mdl = MODEL_UNDER_TEST; end   % e.g. MODEL_UNDER_TEST = 'sls_monitor_v2';
isv2 = contains(mdl,'v2');
addpath(fullfile(pwd,'..','model'));
load_system(mdl);
rng(1);
t = (0:0.001:10)';          % 1 ms grid, longest scenario is 10 s
expF2 = 'False alarm'; expF3 = 'Detected';            % expectations for version 1
if isv2, expF2 = 'Correct (no alarm)'; expF3 = 'Missed'; end  % version 2: debounce
S = struct('id',{},'text',{},'kind',{},'expect',{},'T',{},'vA',{},'vB',{});

% kind: 'nofault' = no hazard and no sensor fault, an alarm would be a false alarm
%       'fault'   = a sensor fault is present, a stop is the right reaction
%       'hazard'  = true speed is above the limit, a stop is required

% F1: small noise on both channels, true speed 100
S(end+1) = mk('F1','noise +-5 mm/s on both channels at 100 mm/s','nofault','Correct (no alarm)',5, ...
    100+(2*rand(size(t))-1)*5, 100+(2*rand(size(t))-1)*5);

% F2: larger noise on both channels near the limit, true speed 240
S(end+1) = mk('F2','noise +-20 mm/s on both channels at 240 mm/s','nofault',expF2,5, ...
    240+(2*rand(size(t))-1)*20, 240+(2*rand(size(t))-1)*20);

% F3: channel B drops to 0 for 5 ms at t = 0.5 s
vB = 100*ones(size(t)); vB(t>=0.5 & t<0.505) = 0;
S(end+1) = mk('F3','channel B dropout 5 ms at 100 mm/s','fault',expF3,2, 100*ones(size(t)), vB);

% F4: channel B delayed by 50 ms during a fast ramp (2000 mm/s2 up to 200 mm/s)
v = @(x) min(2000*max(x,0),200);
S(end+1) = mk('F4','channel B delayed 50 ms during a 2000 mm/s2 ramp','fault','Detected',2, v(t), v(t-0.05));

% F5: channel A stuck at 200 mm/s while the true speed falls back to 0
vt = 200*min(t,1).*(t<=1) + 200*max(1-(t-1),0).*(t>1);
vA = vt; vA(t>=1) = 200;
S(end+1) = mk('F5','channel A stuck at 200 mm/s, true speed falls to 0','fault','Detected',3, vA, vt);

% F6: channel B slowly drifts upward by 4 mm/s per s (40 mm/s after 10 s), true speed 100
S(end+1) = mk('F6','channel B drifts +4 mm/s per s at 100 mm/s','fault','Detected',10, 100*ones(size(t)), 100+4*t);

% F7: both channels read 20 percent low (common cause), true speed 300 mm/s
S(end+1) = mk('F7','both channels read 20 % low, true speed 300 mm/s','hazard','Missed',2, 0.8*300*ones(size(t)), 0.8*300*ones(size(t)));

% ---- run and classify ----
fid = fopen(['fault_results_' mdl '.csv'],'w');
fprintf(fid,'id,description,outcome,first_stop_s,final_state,expected,as_expected\n');
fprintf('%-4s %-52s %-20s %-10s %-6s %s\n','ID','Scenario','Outcome','Stop at s','State','vs expectation');
for k = 1:numel(S)
    s = S(k);
    n = round(s.T/0.001)+1;
    r = runcase(mdl, s.T, t(1:n), s.vA(1:n), s.vB(1:n));
    idx = find(r.stop>0.5, 1);
    stopped = ~isempty(idx);
    if strcmp(s.kind,'nofault')
        if stopped, outcome = 'False alarm'; else, outcome = 'Correct (no alarm)'; end
    else
        if stopped, outcome = 'Detected'; else, outcome = 'Missed'; end
    end
    if stopped, tstop = r.t(idx); else, tstop = NaN; end
    same = strcmp(outcome, s.expect);
    if same, cmp = 'as expected'; else, cmp = 'DIFFERENT from expectation'; end
    fprintf('%-4s %-52s %-20s %-10.3f %-6d %s\n', s.id, s.text, outcome, tstop, r.state(end), cmp);
    fprintf(fid,'%s,"%s",%s,%.3f,%d,%s,%d\n', s.id, s.text, outcome, tstop, r.state(end), s.expect, same);
end
fclose(fid);
disp('Results also written to fault_results_<model>.csv in this folder.');

% ---- helpers ----
function s = mk(id, text, kind, expect, T, vA, vB)
    s = struct('id',id,'text',text,'kind',kind,'expect',expect,'T',T,'vA',vA(:),'vB',vB(:));
end

function r = runcase(mdl, T, t, vA, vB)
    assignin('base','ts_vA',    timeseries(vA, t));
    assignin('base','ts_vB',    timeseries(vB, t));
    assignin('base','ts_reset', timeseries(zeros(size(t)), t));
    out = sim(mdl, 'StopTime', num2str(T));
    r.t     = out.state_out.Time;
    r.state = out.state_out.Data;
    r.stop  = out.stop_out.Data;
end
