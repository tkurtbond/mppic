% Lines, arcs and splines in plain MetaPost, and their arrowheads:
% drawarrow and drawdblarrow, ahlength and ahangle from arrowht and
% arrowwid; a dashed line with filldraw arrowhead; open heads.
if unknown mppicbaselineskip: mppicbaselineskip := 12bp; fi
if unknown mppiclinewidth: mppiclinewidth := 0.4pt; fi
vardef mppicopenhead expr p = save q; path q; q = arrowhead p; subpath (0, length q - 1) of q enddef;
beginfig(1);
draw ((0,0)--(36,0)) withpen pencircle scaled mppiclinewidth;
interim ahlength := 7.2; interim ahangle := 28.0725;
drawarrow ((36,0)--(72,0)) withpen pencircle scaled mppiclinewidth;
interim ahlength := 7.2; interim ahangle := 28.0725;
drawarrow reverse ((72,0)--(108,0)) withpen pencircle scaled mppiclinewidth;
interim ahlength := 7.2; interim ahangle := 28.0725;
drawdblarrow ((108,0)--(144,0)) withpen pencircle scaled mppiclinewidth;
interim ahlength := 7.2; interim ahangle := 28.0725;
drawarrow ((144,0)--(216,0)--(216,36)--(252,36)) withpen pencircle scaled mppiclinewidth;
interim ahlength := 7.2; interim ahangle := 28.0725;
draw ((252,36)--(288,36)) withpen pencircle scaled mppiclinewidth dashed dashpattern(on 3.6 off 3.6);
filldraw arrowhead ((252,36)--(288,36)) withpen pencircle scaled mppiclinewidth;
interim ahlength := 7.2; interim ahangle := 28.0725;
draw ((288,36)--(324,36)) withpen pencircle scaled mppiclinewidth dashed dashpattern(off 1.8 on 0 off 1.8);
filldraw arrowhead reverse ((288,36)--(324,36)) withpen pencircle scaled mppiclinewidth;
filldraw arrowhead ((288,36)--(324,36)) withpen pencircle scaled mppiclinewidth;
interim ahlength := 7.2; interim ahangle := 28.0725;
filldraw arrowhead ((324,36)--(360,36)) withpen pencircle scaled mppiclinewidth;
draw ((360,36)--(432,36)--(432,0)) withpen pencircle scaled mppiclinewidth dashed dashpattern(on 7.2 off 7.2);
interim ahlength := 21.6; interim ahangle := 36.8699;
drawarrow ((432,0)--(432,-36)) withpen pencircle scaled 3pt;
interim ahlength := 7.2; interim ahangle := 28.0725;
draw ((432,-36)--(432,-72)) withpen pencircle scaled mppiclinewidth;
draw mppicopenhead ((432,-36)--(432,-72)) withpen pencircle scaled mppiclinewidth;
interim ahlength := 7.2; interim ahangle := 28.0725;
draw ((432,-72)--(432,-108)) withpen pencircle scaled mppiclinewidth;
draw mppicopenhead reverse ((432,-72)--(432,-108)) withpen pencircle scaled mppiclinewidth;
draw mppicopenhead ((432,-72)--(432,-108)) withpen pencircle scaled mppiclinewidth;
interim ahlength := 7.2; interim ahangle := 28.0725;
draw ((432,-108)--(432,-144)) withpen pencircle scaled mppiclinewidth dashed dashpattern(on 3.6 off 3.6);
draw mppicopenhead reverse ((432,-108)--(432,-144)) withpen pencircle scaled mppiclinewidth;
draw ((432,-144)..controls (432,-153.9411) and (440.0589,-162)..(450,-162)) withpen pencircle scaled mppiclinewidth;
draw ((468,-180)..controls (468,-170.0589) and (459.9411,-162)..(450,-162)) withpen pencircle scaled mppiclinewidth;
interim ahlength := 7.2; interim ahangle := 28.0725;
drawarrow ((468,-180)..controls (468,-189.9411) and (476.0589,-198)..(486,-198)) withpen pencircle scaled mppiclinewidth;
interim ahlength := 7.2; interim ahangle := 28.0725;
drawdblarrow ((504,-216)..controls (504,-206.0589) and (495.9411,-198)..(486,-198)) withpen pencircle scaled mppiclinewidth;
draw ((504,-216)..controls (563.6468,-96.7065) and (515.2935,48.3532)..(396,108)..controls (276.7065,167.6468) and (131.6468,119.2935)..(72,0)) withpen pencircle scaled mppiclinewidth;
draw ((288,0)..controls (273.5693,31.9675) and (247.9675,57.5693)..(216,72)) withpen pencircle scaled mppiclinewidth;
draw ((108,-36)..controls (167.6468,-36) and (216,12.3532)..(216,72)) withpen pencircle scaled mppiclinewidth dashed dashpattern(on 3.6 off 3.6);
interim ahlength := 7.2; interim ahangle := 28.0725;
drawarrow reverse ((216,72)..controls (156.3532,72) and (108,23.6468)..(108,-36)) withpen pencircle scaled mppiclinewidth;
interim ahlength := 7.2; interim ahangle := 28.0725;
drawarrow ((216,72)--(252,72)..controls (276,72) and (288,78)..(288,90)..controls (288,102) and (300,108)..(324,108)..controls (348,108) and (360,96)..(360,72)--(360,36)) withpen pencircle scaled mppiclinewidth;
draw ((360,36)--(396,36)..controls (420,36) and (432,48)..(432,72)--(432,108)) withpen pencircle scaled mppiclinewidth dashed dashpattern(on 3.6 off 3.6);
draw ((432,108)--(468,108)..controls (492,108) and (504,120)..(504,144)--(504,180)) withpen pencircle scaled mppiclinewidth;
interim ahlength := 7.2; interim ahangle := 28.0725;
drawarrow reverse ((504,180)--(504,252)) withpen pencircle scaled mppiclinewidth;
endfig;
end
