if unknown mppicbaselineskip: mppicbaselineskip := 12bp; fi
if unknown mppiclinewidth: mppiclinewidth := 0.4pt; fi
vardef mppicopenhead expr p = save q; path q; q = arrowhead p; subpath (0, length q - 1) of q enddef;
beginfig(1);
draw ((0,0)--(36,36)) withpen pencircle scaled mppiclinewidth;
draw thelabel(btex a etex, (18,18+0.5mppicbaselineskip)) rotatedaround((18,18), 45);
draw thelabel(btex b etex, (18,18-0.5mppicbaselineskip)) rotatedaround((18,18), 45);
interim ahlength := 7.2; interim ahangle := 28.0725;
drawarrow ((36,36)--(36,72)) withpen pencircle scaled mppiclinewidth;
draw thelabel(btex up etex, (36,54)) rotatedaround((36,54), 90);
draw ((36,72)--(0,72)) withpen pencircle scaled mppiclinewidth;
draw thelabel(btex left etex, (18,72)) rotatedaround((18,72), 180);
draw ((0,0)--(36,36)..controls (60,60) and (84,60)..(108,36)--(144,0)) withpen pencircle scaled mppiclinewidth;
label(btex s etex, (72,0));
draw ((144,0)..controls (134.0589,0) and (126,-8.0589)..(126,-18)) withpen pencircle scaled mppiclinewidth;
draw thelabel(btex arc etex, (144,-18)) rotatedaround((144,-18), -135);
draw ((108,-36)..controls (117.9411,-36) and (126,-27.9411)..(126,-18)) withpen pencircle scaled mppiclinewidth;
draw thelabel(btex cw etex, (108,-18)) rotatedaround((108,-18), -135);
draw ((0,0)--(72,0)--(72,72)--cycle) withpen pencircle scaled mppiclinewidth;
draw thelabel(btex p etex, (48,24)) rotatedaround((48,24), 45);
label(btex m etex, (108,108));
draw ((162,90)--(162,126)--(108,126)--(108,90)--cycle) withpen pencircle scaled mppiclinewidth;
label(btex b etex, (135,108));
draw ((0,0)--(0,0)) withpen pencircle scaled mppiclinewidth;
label(btex z etex, (0,0));
draw ((0,0)--(36,36)) withpen pencircle scaled mppiclinewidth;
interim labeloffset := 0;
draw thelabel.rt(btex l etex, (18,18)) rotatedaround((18,18), 45);
draw ((36,36)--(72,0)) withpen pencircle scaled mppiclinewidth;
draw thelabel.lft(btex r etex, (54,18)) rotatedaround((54,18), -45);
endfig;
end
