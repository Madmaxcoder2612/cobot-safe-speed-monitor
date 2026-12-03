% run_tests.m
% Runs test scenarios T1 to T10 from DESIGN.md on the model sls_monitor and prints PASS/FAIL.
% Needs the top level from build_top_level.m (ts_vA, ts_vB, ts_reset in; state_out,
% stop_out, dstop_out out). No paid toolbox needed.
% Run with the current folder set to the 'tests' folder.

mdl = 'sls_monitor';
if exist('MODEL_UNDER_TEST','var'), mdl = MODEL_UNDER_TEST; end   % e.g. MODEL_UNDER_TEST = 'sls_monitor_v2';
isv2 = contains(mdl,'v2');
settle = 0.01;  dexp = 30.2083;        % version 1
if isv2, settle = 0.05; dexp = 35.2083; end  % version 2: 20 ms debounce, reaction time 0.12 s
addpath(fullfile(pwd,'..','model'));
load_system(mdl);
results = {};

% ---- test definitions: each returns pass (logical) ----
t0 = 0.001; % small settling time after an input change (s)

% T1: both slow, Normal
r = runcase(mdl, 5, @(t) 100*ones(size(t)), @(t) 100*ones(size(t)), @(t) zeros(size(t)));
results(end+1,:) = {'T1 both slow -> Normal, stop=0', all(r.state==0) && all(r.stop==0)};

% T2: ramp 0..240 over 10 s, Warning from 225 (t = 9.375 s)
f = @(t) 24*t;
r = runcase(mdl, 10, f, f, @(t) zeros(size(t)));
ok = all(r.state(r.t<9.30)==0) && all(r.state(r.t>9.45)==1) && all(r.stop==0);
results(end+1,:) = {'T2 ramp -> Warning from 225, stop=0', ok};

% T3: step to 260 at 2 s, back to 0 at 4 s without reset: SafeStop latched
f = @(t) 260*(t>=2 & t<4);
r = runcase(mdl, 6, f, f, @(t) zeros(size(t)));
ok = all(r.state(r.t<1.99)==0) && all(r.state(r.t>2+settle)==2) && all(r.stop(r.t>2+settle)==1);
results(end+1,:) = {'T3 over limit -> SafeStop, latched', ok};

% T4: channels differ by 40 -> Fault
r = runcase(mdl, 2, @(t) 100*ones(size(t)), @(t) 140*ones(size(t)), @(t) zeros(size(t)));
results(end+1,:) = {'T4 diff 40 -> Fault, stop=1', all(r.state(r.t>settle)==3) && all(r.stop(r.t>settle)==1)};

% T5: one channel stuck at 0, other high -> Fault
r = runcase(mdl, 2, @(t) 200*ones(size(t)), @(t) zeros(size(t)), @(t) zeros(size(t)));
results(end+1,:) = {'T5 channel stuck at 0 -> Fault', all(r.state(r.t>settle)==3)};

% T6: SafeStop; reset at speed 100 ignored; reset at speed 0 accepted
f = @(t) 300*(t<1) + 100*(t>=1 & t<2);
rs = @(t) double((t>=1.5 & t<1.6) | (t>=2.5 & t<2.6));
r = runcase(mdl, 3, f, f, rs);
ok = all(r.state(r.t>1.65 & r.t<2.0)==2) && all(r.state(r.t>2.65)==0);
% speed drops to 100 only until t=2, then 0
results(end+1,:) = {'T6 reset ignored at speed, accepted at standstill', ok};

% T7: boundaries
r = runcase(mdl, 1, @(t) 250*ones(size(t)), @(t) 250*ones(size(t)), @(t) zeros(size(t)));
a = all(r.state(r.t>settle)==1);
r = runcase(mdl, 1, @(t) 250.1*ones(size(t)), @(t) 250.1*ones(size(t)), @(t) zeros(size(t)));
b = all(r.state(r.t>settle)==2);
r = runcase(mdl, 1, @(t) 265*ones(size(t)), @(t) 235*ones(size(t)), @(t) zeros(size(t)));
c = all(r.state(r.t>settle)==2);   % diff exactly 30 is not a fault
r = runcase(mdl, 1, @(t) 230*ones(size(t)), @(t) 260.1*ones(size(t)), @(t) zeros(size(t)));
d = all(r.state(r.t>settle)==3);   % diff 30.1 is a fault
results(end+1,:) = {'T7 boundaries 250 / 250.1 / diff 30 / diff 30.1', a && b && c && d};

% T8: stopping distance at 250 mm/s about 30.2 mm
r = runcase(mdl, 1, @(t) 250*ones(size(t)), @(t) 250*ones(size(t)), @(t) zeros(size(t)));
results(end+1,:) = {sprintf('T8 stopping distance at 250 mm/s = %.1f mm', dexp), abs(r.dstop(end)-dexp) < 0.05};

% T9: 255 / 230, diff 25 -> SafeStop (max is used, not the average)
r = runcase(mdl, 1, @(t) 255*ones(size(t)), @(t) 230*ones(size(t)), @(t) zeros(size(t)));
results(end+1,:) = {'T9 255/230 -> SafeStop (max, not average)', all(r.state(r.t>settle)==2)};

% T10: Fault, reset at standstill, then channel stuck again -> Fault again
fa = @(t) 200*(t<1) + 0*(t>=1 & t<2) + 50*(t>=2);
fb = @(t) zeros(size(t));
rs = @(t) double(t>=1.5 & t<1.6);
r = runcase(mdl, 3, fa, fb, rs);
ok = all(r.state(r.t>settle & r.t<1.49)==3) && all(r.state(r.t>1.65 & r.t<1.95)==0) && all(r.state(r.t>2.1)==3);
results(end+1,:) = {'T10 reset from Fault, then Fault again', ok};

% ---- report ----
npass = 0;
fid = fopen(['test_results_' mdl '.txt'],'w');
fprintf(fid,'Model: %s   MATLAB %s\n', mdl, version('-release'));
for k = 1:size(results,1)
    if results{k,2}, s = 'PASS'; npass = npass+1; else, s = 'FAIL'; end
    fprintf('%s  %s\n', s, results{k,1});
    fprintf(fid,'%s  %s\n', s, results{k,1});
end
fprintf('%d/%d PASS\n', npass, size(results,1));
fprintf(fid,'%d/%d PASS\n', npass, size(results,1));
fclose(fid);
disp('Results also written to test_results_<model>.txt in this folder.');

% ---- helper ----
function r = runcase(mdl, T, fA, fB, fR)
    t = (0:0.001:T)';
    assignin('base','ts_vA',    timeseries(fA(t), t));
    assignin('base','ts_vB',    timeseries(fB(t), t));
    assignin('base','ts_reset', timeseries(fR(t), t));
    out = sim(mdl, 'StopTime', num2str(T));
    r.t     = out.state_out.Time;
    r.state = out.state_out.Data;
    r.stop  = out.stop_out.Data;
    r.dstop = out.dstop_out.Data;
end
