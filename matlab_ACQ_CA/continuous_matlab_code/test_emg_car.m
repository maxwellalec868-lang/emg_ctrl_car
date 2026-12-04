% Offline math/command checks; no hardware is opened.
cfg=emg_car_config();
rest=[.02 .02]; contraction=[.20 .20]; threshold=[.04 .04];
x=repmat([.20 .02],250,1); x(2:2:end,:)=-x(2:2:end,:);
[u,r,target]=control03b_car(x,rest,contraction,threshold,[1 1],[1 1],[0 0],[0 0]);
assert(max(abs(r-[.20 .02]))<1e-10 && max(abs(u-[1 0]))<1e-10);
[u,~,~]=control03b_car(x,rest,contraction,threshold,[1 1],[.25 .25],[0 0],[0 0]);
assert(max(abs(u-[.25 0]))<1e-10);
[c,a,arm]=emg_car_command([0 0],[false false],true,true,cfg); assert(c==1 && arm && ~any(a));
[c,a,arm]=emg_car_command([.8 0],[false false],true,true,cfg); assert(c==5 && arm && a(1));
[c,a,arm]=emg_car_command([0 .8],[false false],true,true,cfg); assert(c==9 && arm && a(2));
[c,a,arm]=emg_car_command([.2 0],[true false],true,true,cfg); assert(c==5 && a(1));
[c,a,arm]=emg_car_command([.8 .8],[false false],true,true,cfg); assert(c==1 && arm && all(a));
[c,a,arm]=emg_car_command([0 .8],a,arm,true,cfg); assert(c==9 && arm && ~a(1) && a(2));
[c,~,arm]=emg_car_command([0 0],[false false],false,true,cfg); assert(c==16 && ~arm);
[c,~,arm]=emg_car_command([.8 0],[true false],true,false,cfg); assert(c==16 && ~arm);
disp('Offline controller and bitmask tests passed.');
