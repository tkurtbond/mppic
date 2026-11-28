% --troff-text: troff's fonts, sizes and special characters as TeX
% (PicTroff), and TeX's special characters printed.
if unknown mppicbaselineskip: mppicbaselineskip := 12bp; fi
if unknown mppiclinewidth: mppiclinewidth := 0.4pt; fi
vardef mppicopenhead expr p = save q; path q; q = arrowhead p; subpath (0, length q - 1) of q enddef;
beginfig(1);
draw ((216,-43.2)--(216,43.2)--(0,43.2)--(0,-43.2)--cycle) withpen pencircle scaled mppiclinewidth;
label(btex {\font\mppicf=cmbx10 at 10pt\mppicf bold} {\font\mppicf=cmti10 at 10pt\mppicf italic} {\font\mppicf=cmbxti10 at 10pt\mppicf both} {\font\mppicf=cmbxti10 at 10pt\mppicf back }{\font\mppicf=cmbx10 at 10pt\mppicf three} etex, (108,0+1.5mppicbaselineskip));
label(btex {\font\mppicf=cmtt10 at 10pt\mppicf type} {\font\mppicf=cmssbx10 at 10pt\mppicf sans} {\font\mppicf=cmtt10 at 10pt\mppicf cb} {\font\mppicf=cmti10 at 10pt\mppicf chancery} sym etex, (108,0+0.5mppicbaselineskip));
label(btex {\font\mppicf=cmr10 at 14pt\mppicf big} {\font\mppicf=cmr10 at 8pt\mppicf small} {\font\mppicf=cmr10 at 12pt\mppicf twelve} {\font\mppicf=cmr10 at 14pt\mppicf x}{\font\mppicf=cmr10 at 9pt\mppicf y}{\font\mppicf=cmr10 at 10.5pt\mppicf z} etex, (108,0-0.5mppicbaselineskip));
label(btex {\font\mppicf=cmbx10 at 14pt\mppicf Big} plain etex, (108,0-1.5mppicbaselineskip));
draw ((453.6,-43.2)--(453.6,43.2)--(237.6,43.2)--(237.6,-43.2)--cycle) withpen pencircle scaled mppiclinewidth;
label(btex a--- b-- c $\alpha$$\beta$$\Gamma$$\Omega$ $\leq$ $\rightarrow$ $\pm$ $\times$ etex, (345.6,0+1.5mppicbaselineskip));
label(btex {\'e}{\"u}{\c c}{\ss}{\~n}{\"y} {\'E}{\AA} {\copyright}$^\circ$${1\over2}$ etex, (345.6,0+0.5mppicbaselineskip));
label(btex \#\$\%\&\_$\{$$\}$\~{}\^{} $<$$>$$|$ $\backslash$$\backslash$ $-$ ``'' `' etex, (345.6,0-0.5mppicbaselineskip));
label(btex x\ y\ z w\kern.1667em v\kern.0833em u\hphantom{0}ts r\/q.p\_o\'{}n\`{}ml . etex, (345.6,0-1.5mppicbaselineskip));
label(btex {\font\mppicf=cmr10 at 8pt\mppicf small text} etex, (345.6,-57.6));
endfig;
end
