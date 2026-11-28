% Strings in plain MetaPost: each a label of its own, btex s etex,
% mppicbaselineskip apart; ljust and rjust as label.rt and label.lft with
% labeloffset 0; above and below half a line up and down.
if unknown mppicbaselineskip: mppicbaselineskip := 12bp; fi
if unknown mppiclinewidth: mppiclinewidth := 0.4pt; fi
vardef mppicopenhead expr p = save q; path q; q = arrowhead p; subpath (0, length q - 1) of q enddef;
beginfig(1);
draw ((54,-18)--(54,18)--(0,18)--(0,-18)--cycle) withpen pencircle scaled mppiclinewidth;
label(btex one etex, (27,0));
draw ((108,-18)--(108,18)--(54,18)--(54,-18)--cycle) withpen pencircle scaled mppiclinewidth;
label(btex one etex, (81,0+0.5mppicbaselineskip));
label(btex two etex, (81,0-0.5mppicbaselineskip));
draw ((162,-18)--(162,18)--(108,18)--(108,-18)--cycle) withpen pencircle scaled mppiclinewidth;
label(btex a etex, (135,0+1mppicbaselineskip));
label(btex b etex, (135,0));
label(btex c etex, (135,0-1mppicbaselineskip));
interim labeloffset := 0;
label.rt(btex left etex, (162,0));
label.lft(btex right etex, (162,0));
label(btex up etex, (162,0+0.5mppicbaselineskip));
label(btex down etex, (162,0-0.5mppicbaselineskip));
label.rt(btex lu etex, (162,0+0.5mppicbaselineskip));
label.lft(btex rd etex, (162,0-0.5mppicbaselineskip));
label(btex x etex, (162,0-0.5mppicbaselineskip));
label.lft(btex y etex, (162,0));
draw ((162,0)--(198,0)) withpen pencircle scaled mppiclinewidth;
label(btex on etex, (180,0+0.5mppicbaselineskip));
label(btex line etex, (180,0));
interim ahlength := 7.2; interim ahangle := 28.0725;
drawarrow ((198,0)--(234,0)) withpen pencircle scaled mppiclinewidth;
label(btex under etex, (216,0));
label(btex over etex, (216,0));
label(btex $x^2$ etex, (234,0+0.5mppicbaselineskip));
label(btex {\it it} etex, (234,0-0.5mppicbaselineskip));
draw (fullcircle scaled 36 shifted (252,0)) withpen pencircle scaled mppiclinewidth;
label(btex second etex, (252,0-0.5mppicbaselineskip));
endfig;
beginfig(2);
draw ((54,-18)--(54,18)--(0,18)--(0,-18)--cycle) withpen pencircle scaled mppiclinewidth;
interim labeloffset := 0;
label.rt(btex $a+b$ etex, (27,0));
endfig;
end
