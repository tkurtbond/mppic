% "command" writes its arguments, which are text, numbers,
% positions and sprintf, as a MetaPost comment, in place (decision
% 45); in a picture with nothing drawn, it is dropped.
if unknown mppicbaselineskip: mppicbaselineskip := 12bp; fi
if unknown mppiclinewidth: mppiclinewidth := 0.4pt; fi
vardef mppicopenhead expr p = save q; path q; q = arrowhead p; subpath (0, length q - 1) of q enddef;
beginfig(1);
% .ds s x is 2.
draw ((54,-18)--(54,18)--(0,18)--(0,-18)--cycle) withpen pencircle scaled mppiclinewidth;
% 50% done
draw (fullcircle scaled 36 shifted (72,0)) withpen pencircle scaled mppiclinewidth;
% p 1, 2 0.75, 0.25 3
endfig;
end
