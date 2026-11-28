% A picture scaled by 1/scale, and one shrunk to fit maxpswid: its points
% and lengths are scaled; line widths and labels are not.
if unknown mppicbaselineskip: mppicbaselineskip := 12bp; fi
if unknown mppiclinewidth: mppiclinewidth := 0.4pt; fi
vardef mppicopenhead expr p = save q; path q; q = arrowhead p; subpath (0, length q - 1) of q enddef;
beginfig(1);
draw ((54,-18)--(54,18)--(0,18)--(0,-18)--cycle) withpen pencircle scaled mppiclinewidth;
label(btex big etex, (27,0));
interim ahlength := 7.2; interim ahangle := 28.0725;
draw ((54,0)--(90,0)) withpen pencircle scaled mppiclinewidth dashed dashpattern(on 3.6 off 3.6);
filldraw arrowhead ((54,0)--(90,0)) withpen pencircle scaled mppiclinewidth;
draw (fullcircle scaled 36 shifted (108,0)) withpen pencircle scaled 2pt;
endfig;
beginfig(2);
draw ((57.6,-14.4)--(57.6,14.4)--(0,14.4)--(0,-14.4)--cycle) withpen pencircle scaled mppiclinewidth;
label(btex four etex, (28.8,0));
interim ahlength := 2.88; interim ahangle := 28.0725;
drawarrow ((57.6,0)--(72,0)) withpen pencircle scaled mppiclinewidth;
endfig;
end
