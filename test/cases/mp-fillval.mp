if unknown mppicbaselineskip: mppicbaselineskip := 12bp; fi
if unknown mppiclinewidth: mppiclinewidth := 0.4pt; fi
vardef mppicopenhead expr p = save q; path q; q = arrowhead p; subpath (0, length q - 1) of q enddef;
beginfig(1);
fill ((54,-18)--(54,18)--(0,18)--(0,-18)--cycle) withcolor 0.7white;
draw ((54,-18)--(54,18)--(0,18)--(0,-18)--cycle) withpen pencircle scaled mppiclinewidth;
fill (fullcircle scaled 36 shifted (72,0)) withcolor 0.7white;
draw (fullcircle scaled 36 shifted (72,0)) withpen pencircle scaled mppiclinewidth;
fill ((144,-18)--(144,18)--(90,18)--(90,-18)--cycle) withcolor 0.2white;
draw ((144,-18)--(144,18)--(90,18)--(90,-18)--cycle) withpen pencircle scaled mppiclinewidth;
draw ((144,0)--(180,0)) withpen pencircle scaled mppiclinewidth dashed dashpattern(on 14.4 off 14.4);
draw ((180,0)--(216,0)) withpen pencircle scaled mppiclinewidth dashed dashpattern(on 7.2 off 7.2);
endfig;
end
