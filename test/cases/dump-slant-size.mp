if unknown mppicbaselineskip: mppicbaselineskip := 12bp; fi
if unknown mppiclinewidth: mppiclinewidth := 0.4pt; fi
vardef mppicopenhead expr p = save q; path q; q = arrowhead p; subpath (0, length q - 1) of q enddef;
beginfig(1);
draw ((54,0)--(90,36)--(36,18)--(0,-18)--cycle) withpen pencircle scaled mppiclinewidth;
draw ((-18,-18)--(-3.6,18)--(68.4,18)--(54,-18)--cycle) withpen pencircle scaled mppiclinewidth;
draw ((36,21.6)--(36,-50.4)--(-18,-36)--(-18,36)--cycle) withpen pencircle scaled mppiclinewidth;
endfig;
end
