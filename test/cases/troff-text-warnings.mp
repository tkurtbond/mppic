% --troff-text: escapes mppic does not translate, and troff's
% warnings and errors, each at its string's line.
if unknown mppicbaselineskip: mppicbaselineskip := 12bp; fi
if unknown mppiclinewidth: mppiclinewidth := 0.4pt; fi
vardef mppicopenhead expr p = save q; path q; q = arrowhead p; subpath (0, length q - 1) of q enddef;
beginfig(1);
draw ((54,-18)--(54,18)--(0,18)--(0,-18)--cycle) withpen pencircle scaled mppiclinewidth;
label(btex move etex, (27,0+1mppicbaselineskip));
label(btex q8 etex, (27,0));
label(btex  etex, (27,0-1mppicbaselineskip));
draw ((108,-18)--(108,18)--(54,18)--(54,-18)--cycle) withpen pencircle scaled mppiclinewidth;
label(btex a etex, (81,0+3.5mppicbaselineskip));
label(btex  etex, (81,0+2.5mppicbaselineskip));
label(btex  etex, (81,0+1.5mppicbaselineskip));
label(btex 2f etex, (81,0+0.5mppicbaselineskip));
label(btex {\font\mppicf=cmr10 at 22pt\mppicf g} etex, (81,0-0.5mppicbaselineskip));
label(btex d etex, (81,0-1.5mppicbaselineskip));
label(btex e etex, (81,0-2.5mppicbaselineskip));
label(btex  etex, (81,0-3.5mppicbaselineskip));
label(btex z etex, (108,0+0.5mppicbaselineskip));
label(btex x etex, (108,0-0.5mppicbaselineskip));
endfig;
end
