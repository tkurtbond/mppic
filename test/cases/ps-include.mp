% A ".PS <file" line is replaced by the file, which is read for pictures
% in its place; a message about it gives its true line, one before
% gpic's (decision 46).
% Text in it.
if unknown mppicbaselineskip: mppicbaselineskip := 12bp; fi
if unknown mppiclinewidth: mppiclinewidth := 0.4pt; fi
vardef mppicopenhead expr p = save q; path q; q = arrowhead p; subpath (0, length q - 1) of q enddef;
beginfig(1);
draw (fullcircle xscaled 54 yscaled 36 shifted (27,0)) withpen pencircle scaled mppiclinewidth;
endfig;
% Text after it.
beginfig(2);
draw (fullcircle scaled 36 shifted (18,0)) withpen pencircle scaled mppiclinewidth;
endfig;
end
