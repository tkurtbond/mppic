if unknown mppicbaselineskip: mppicbaselineskip := 12bp; fi
if unknown mppiclinewidth: mppiclinewidth := 0.4pt; fi
vardef mppicopenhead expr p = save q; path q; q = arrowhead p; subpath (0, length q - 1) of q enddef;
beginfig(1);
draw ((360,-144)--(360,144)--(-72,144)--(-72,-144)--cycle) withpen pencircle scaled mppiclinewidth;
draw ((27,-18)--(41.4,18)--(-12.6,18)--(-27,-18)--cycle) withpen pencircle scaled mppiclinewidth;
draw ((81,-10.8)--(81,25.2)--(27,18)--(27,-18)--cycle) withpen pencircle scaled mppiclinewidth;
draw ((135,-10.8)--(120.6,25.2)--(66.6,18)--(81,-18)--cycle) withpen pencircle scaled mppiclinewidth;
fill ((207,-18)--(221.4,18)--(149.4,18)--(135,-18)--cycle) withcolor 0.5white;
draw ((207,-18)--(221.4,18)--(149.4,18)--(135,-18)--cycle) withpen pencircle scaled mppiclinewidth;
draw ((-36,-90)--(-21.6,-54)--(50.4,-54)--(36,-90)--cycle) withpen pencircle scaled mppiclinewidth;
draw ((72,-75.6)--(72,-39.6)--(144,-54)--(144,-90)--cycle) withpen pencircle scaled mppiclinewidth;
draw ((243,-36)--(257.4,-108)--(203.4,-108)--(189,-36)--cycle) withpen pencircle scaled mppiclinewidth;
draw ((351,-21.6)--(351,-93.6)--(297,-108)--(297,-36)--cycle) withpen pencircle scaled mppiclinewidth;
draw ((-36,115.2)--(-21.6,43.2)--(50.4,36)--(36,108)--cycle) withpen pencircle scaled mppiclinewidth;
endfig;
end
