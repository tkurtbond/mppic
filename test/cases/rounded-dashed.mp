if unknown mppicbaselineskip: mppicbaselineskip := 12bp; fi
if unknown mppiclinewidth: mppiclinewidth := 0.4pt; fi
vardef mppicopenhead expr p = save q; path q; q = arrowhead p; subpath (0, length q - 1) of q enddef;
beginfig(1);
draw ((7.2,-18)--(46.8,-18)..controls (50.7765,-18) and (54,-14.7765)..(54,-10.8)--(54,10.8)..controls (54,14.7765) and (50.7765,18)..(46.8,18)--(7.2,18)..controls (3.2235,18) and (0,14.7765)..(0,10.8)--(0,-10.8)..controls (0,-14.7765) and (3.2235,-18)..cycle) withpen pencircle scaled mppiclinewidth dashed dashpattern(on 3.6 off 3.6);
draw ((61.2,-18)--(100.8,-18)..controls (104.7765,-18) and (108,-14.7765)..(108,-10.8)--(108,10.8)..controls (108,14.7765) and (104.7765,18)..(100.8,18)--(61.2,18)..controls (57.2235,18) and (54,14.7765)..(54,10.8)--(54,-10.8)..controls (54,-14.7765) and (57.2235,-18)..cycle) withpen pencircle scaled mppiclinewidth dashed dashpattern(off 1.8 on 0 off 1.8);
fill ((115.2,-18)--(154.8,-18)..controls (158.7765,-18) and (162,-14.7765)..(162,-10.8)--(162,10.8)..controls (162,14.7765) and (158.7765,18)..(154.8,18)--(115.2,18)..controls (111.2235,18) and (108,14.7765)..(108,10.8)--(108,-10.8)..controls (108,-14.7765) and (111.2235,-18)..cycle) withcolor 0.5white;
draw ((115.2,-18)--(154.8,-18)..controls (158.7765,-18) and (162,-14.7765)..(162,-10.8)--(162,10.8)..controls (162,14.7765) and (158.7765,18)..(154.8,18)--(115.2,18)..controls (111.2235,18) and (108,14.7765)..(108,10.8)--(108,-10.8)..controls (108,-14.7765) and (111.2235,-18)..cycle) withpen pencircle scaled mppiclinewidth dashed dashpattern(on 1.44 off 1.44);
endfig;
end
