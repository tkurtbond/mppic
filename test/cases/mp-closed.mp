% Closed shapes in plain MetaPost: boxes and polygons as paths, circles
% and ellipses from fullcircle, fill as grey (1 - v)white, filled before
% the outline, dashes and dots as dash patterns, thickness in points.
if unknown mppicbaselineskip: mppicbaselineskip := 12bp; fi
if unknown mppiclinewidth: mppiclinewidth := 0.4pt; fi
vardef mppicopenhead expr p = save q; path q; q = arrowhead p; subpath (0, length q - 1) of q enddef;
beginfig(1);
draw ((34.6415,-11.5472)--(34.6415,11.5472)--(0,11.5472)--(0,-11.5472)--cycle) withpen pencircle scaled mppiclinewidth;
draw (fullcircle scaled 23.0943 shifted (46.1887,0)) withpen pencircle scaled mppiclinewidth;
draw (fullcircle xscaled 34.6415 yscaled 23.0943 shifted (75.0566,0)) withpen pencircle scaled mppiclinewidth;
fill ((127.0189,-11.5472)--(127.0189,11.5472)--(92.3774,11.5472)--(92.3774,-11.5472)--cycle) withcolor 0.5white;
draw ((127.0189,-11.5472)--(127.0189,11.5472)--(92.3774,11.5472)--(92.3774,-11.5472)--cycle) withpen pencircle scaled mppiclinewidth;
fill (fullcircle scaled 23.0943 shifted (138.566,0)) withcolor 0.7white;
draw (fullcircle scaled 23.0943 shifted (138.566,0)) withpen pencircle scaled mppiclinewidth;
fill (fullcircle xscaled 34.6415 yscaled 23.0943 shifted (167.434,0)) withcolor 0white;
draw (fullcircle xscaled 34.6415 yscaled 23.0943 shifted (167.434,0)) withpen pencircle scaled mppiclinewidth;
fill ((219.3962,-11.5472)--(219.3962,11.5472)--(184.7547,11.5472)--(184.7547,-11.5472)--cycle) withcolor 0white;
draw ((219.3962,-11.5472)--(219.3962,11.5472)--(184.7547,11.5472)--(184.7547,-11.5472)--cycle) withpen pencircle scaled mppiclinewidth;
draw ((254.0377,-11.5472)--(254.0377,11.5472)--(219.3962,11.5472)--(219.3962,-11.5472)--cycle) withpen pencircle scaled mppiclinewidth dashed dashpattern(on 2.3094 off 2.3094);
draw ((288.6792,-11.5472)--(288.6792,11.5472)--(254.0377,11.5472)--(254.0377,-11.5472)--cycle) withpen pencircle scaled mppiclinewidth dashed dashpattern(off 1.1547 on 0 off 1.1547);
fill (fullcircle scaled 23.0943 shifted (300.2264,0)) withcolor 0.5white;
draw (fullcircle scaled 23.0943 shifted (300.2264,0)) withpen pencircle scaled mppiclinewidth dashed dashpattern(on 4.6189 off 4.6189);
draw (fullcircle xscaled 34.6415 yscaled 23.0943 shifted (329.0943,0)) withpen pencircle scaled mppiclinewidth dashed dashpattern(off 1.1547 on 0 off 1.1547);
fill ((415.6981,-11.5472)--(415.6981,11.5472)--(381.0566,11.5472)--(381.0566,-11.5472)--cycle) withcolor 0.5white;
draw ((450.3396,-11.5472)--(450.3396,11.5472)--(415.6981,11.5472)--(415.6981,-11.5472)--cycle) withpen pencircle scaled mppiclinewidth dashed dashpattern(on 2.3094 off 2.3094);
fill ((484.9811,-11.5472)--(484.9811,11.5472)--(450.3396,11.5472)--(450.3396,-11.5472)--cycle) withcolor 0.5white;
draw ((519.6226,-11.5472)--(519.6226,11.5472)--(484.9811,11.5472)--(484.9811,-11.5472)--cycle) withpen pencircle scaled 2pt;
draw (fullcircle scaled 23.0943 shifted (531.1698,0)) withpen pencircle scaled 0pt;
draw (fullcircle xscaled 34.6415 yscaled 23.0943 shifted (560.0377,0)) withpen pencircle scaled 1.5pt;
draw ((612,-11.5472)--(612,11.5472)--(577.3585,11.5472)--(577.3585,-11.5472)--cycle) withpen pencircle scaled mppiclinewidth;
fill ((0,-46.1887)--(23.0943,-46.1887)--cycle) withcolor 0.5white;
draw ((0,-46.1887)--(23.0943,-46.1887)--cycle) withpen pencircle scaled mppiclinewidth;
draw ((23.0943,-46.1887)--(46.1887,-46.1887)--cycle) withpen pencircle scaled mppiclinewidth dashed dashpattern(on 2.3094 off 2.3094);
endfig;
end
