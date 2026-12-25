%%
%% Copyright (c) 2014 Shin'ya Ueoka <ibenza@i-beam.org>
%%

\NeedsTeXFormat{pLaTeX2e}
\ProvidesClass{jletteraddress}

%% Font options (default: mincho)
%% check_font.lua also reads the font file names from these lines
\def\jla@font{}
\DeclareOption{mincho}{\def\jla@font{}}
\DeclareOption{mouhitsu}{\def\jla@font{kouzan-mouhitsu.ttf}}
\DeclareOption{kaisho}{\def\jla@font{KleeOne-SemiBold.ttf}}
\DeclareOption*{\ClassError{jletteraddress}{Unknown font option `\CurrentOption'}{}}
\ProcessOptions\relax

\LoadClass[]{article}

\usepackage{plext}
\usepackage{xstring}
\usepackage{adjustbox}
\ifx\kanjiskip\undefined\else
  \usepackage{atbegshi}
  \ifx\ucs\undefined
    \ifnum 42146=\euc"A4A2
      \AtBeginShipoutFirst{\special{pdf:tounicode EUC-UCS2}}
    \else
      \AtBeginShipoutFirst{\special{pdf:tounicode 90ms-RKSJ-UCS2}}
    \fi
  \else
    \AtBeginShipoutFirst{\special{pdf:tounicode UTF8-UCS2}}
  \fi
  \usepackage[dvipdfmx]{hyperref}

  %% PDF string definitions for renmei commands (to avoid hyperref warnings)
  %% These provide safe text-only versions for PDF bookmarks and metadata
  \pdfstringdefDisableCommands{%
    \def\fallbackfont#1{#1}%
    \def\renmei#1{#1}%
    \def\renmeiname#1#2#3{#1 #2 #3 }%
    \def\renmeinamewithspace#1#2#3{#2 #3 }%
  }

  %% Replace Mincho with the selected font, and keep the real Mincho as the
  %% gothic family for the characters that the selected font does not have
  \ifx\jla@font\@empty\else
    \usepackage[unicode]{pxchfon}
    \setminchofont{\jla@font}
    \setgothicfont{HaranoAjiMincho-Regular.otf}
  \fi

  %% Set a paper size for dvipdfmx
  \special{papersize=100truemm,148truemm}
\fi

%% Layouts
\setlength{\hoffset}{-1truein}
\setlength{\voffset}{-1truein}
\setlength{\oddsidemargin}{0pt}
\setlength{\evensidemargin}{0pt}
\setlength{\topmargin}{0pt}
\setlength{\topmargin}{0pt}
\setlength{\headheight}{0pt}
\setlength{\headsep}{0pt}
\setlength{\paperwidth}{100truemm}
\setlength{\paperheight}{148truemm}

\setlength{\tabcolsep}{0pt}
\setlength\tabbingsep{0pt}
\setlength{\unitlength}{1truemm} %

%% Temporary boxes for renmei display
\newbox\@renmei@tempbox

%% Set one line of vertical text, shrinking the font only if it is too long
%% Use this at the beginning of a <t> parbox
%% #1: available length, #2: normal font size (pt), #3: text
\newbox\@fitline@box
\def\@fitline#1#2#3{%
  \fontsize{#2pt}{0pt}\selectfont
  \setbox\@fitline@box=\hbox{#3}%
  \@whiledim\wd\@fitline@box>#1\do{%
    \@tempdima=.97\dimexpr\f@size pt\relax
    \fontsize{\strip@pt\@tempdima}{0pt}\selectfont
    \kanjiskip=.97\kanjiskip
    \setbox\@fitline@box=\hbox{#3}%
    % Give up at an unreadable size
    \ifdim\@tempdima<4pt \wd\@fitline@box=\z@ \fi
  }%
}

%% Characters missing in the selected font (inserted by check_font.lua)
\DeclareRobustCommand\fallbackfont[1]{%
  {\ifx\jla@font\@empty\else\gtfamily\fi #1}}

%% Sender macros
\def\sendername#1{\gdef\@sendername{#1}\gdef\@sendernamecmd{#1}}
\def\senderpostcode#1{\gdef\@senderpostcode{#1}}
\def\senderaddressa#1{\gdef\@senderaddressa{#1}}
\def\senderaddressb#1{\gdef\@senderaddressb{#1}}

%% Renmei command for multiple names (連名用コマンド)
%% Usage: \renmei{<column><column>...}
%% Columns are listed from left to right, so the first person comes last.
%% Each column is one of:
%%   \renmeiname{surname}{given_name}{honorific}
%%   \renmeinamewithspace{surname}{given_name}{honorific}
%%     The surname is not printed; it only reserves its height.
%% The given names and the honorifics of all columns start at the same height,
%% which is decided by the longest surname and the longest given name.
%% Example (山田 太郎・花子・林 一郎):
%%   \renmei{\renmeiname{林}{一郎}{様}\renmeinamewithspace{山田}{花子}{様}\renmeiname{山田}{太郎}{様}}
\DeclareRobustCommand\renmei[1]{%
  \hbox{%
    \global\@renmei@fontsize=27pt
    \global\@renmei@kanjiskip=\kanjiskip
    \@renmei@measure{#1}%
    % Aligning a very long name (such as a company) would make everyone tiny
    \ifdim\@renmei@fontsize<18pt \let\@renmei@column\@renmei@freecolumn \fi
    \ignorespaces#1\unskip
  }%
}
\DeclareRobustCommand\renmeiname[3]{\@renmei@column{#1}{#1}{#2}{#3}}
\DeclareRobustCommand\renmeinamewithspace[3]{%
  % In vertical writing, the width of the surname becomes its height
  \@renmei@column{#1}{\setbox\@renmei@tempbox=\hbox{#1}\hskip\wd\@renmei@tempbox}{#2}{#3}%
}

%% Longest surname, given name and honorific, and the common font size
\newdimen\@renmei@surnamewd
\newdimen\@renmei@givenwd
\newdimen\@renmei@honorificwd
\newdimen\@renmei@totalwd
\newdimen\@renmei@fontsize
\newdimen\@renmei@kanjiskip

%% Measure all columns, and shrink the common font size until they fit
\def\@renmei@measure#1{%
  \global\@renmei@surnamewd=\z@
  \global\@renmei@givenwd=\z@
  \global\@renmei@honorificwd=\z@
  \setbox\@renmei@tempbox=\hbox{\parbox<t>[t]{30zw}{%
    \@renmei@setfont
    \let\@renmei@column\@renmei@measurecolumn
    #1%
    \global\@renmei@totalwd=\dimexpr\@renmei@surnamewd+1zw+\@renmei@givenwd+1zw+\@renmei@honorificwd\relax
  }}%
  \@tempswafalse
  \ifdim\@renmei@totalwd>90truemm \ifdim\@renmei@fontsize<18pt \else \@tempswatrue \fi\fi
  \if@tempswa
    \global\@renmei@fontsize=.97\@renmei@fontsize
    \global\@renmei@kanjiskip=.97\@renmei@kanjiskip
    \expandafter\@firstofone
  \else
    \expandafter\@gobble
  \fi
  {\@renmei@measure{#1}}%
}
\def\@renmei@setfont{%
  \fontsize{\strip@pt\@renmei@fontsize}{0pt}\selectfont
  \kanjiskip=\@renmei@kanjiskip
}

%% The following commands handle one column
%% #1: surname, #2: surname to print (or a space), #3: given name, #4: honorific
\def\@renmei@measurecolumn#1#2#3#4{%
  \@renmei@max\@renmei@surnamewd{#1}%
  \@renmei@max\@renmei@givenwd{#3}%
  \@renmei@max\@renmei@honorificwd{#4}%
}
\def\@renmei@max#1#2{%
  \setbox\@renmei@tempbox=\hbox{#2}%
  \ifdim\wd\@renmei@tempbox>#1\global#1=\wd\@renmei@tempbox \fi
}

%% Print a column followed by the gap to the next one
%% (\renmei removes the gap after the last column)
%% The wide parbox prevents a name from wrapping to multiple columns
\def\@renmei@column#1#2#3#4{%
  \parbox<t>[t]{30zw}{%
    \@renmei@setfont
    \noindent
    \hbox to\@renmei@surnamewd{#2\hfil}%
    \hskip1zw
    \hbox to\@renmei@givenwd{#3\hfil}%
    \hskip1zw
    #4%
  }%
  \hskip1.5truemm
  \ignorespaces
}

%% The same, but without aligning the parts with the other columns
\def\@renmei@freecolumn#1#2#3#4{%
  \parbox<t>[t]{30zw}{%
    \@fitline{90truemm}{27}{#2\hskip1zw #3\hskip1zw #4}%
    \noindent
    #2%
    \hskip1zw
    #3%
    \hskip1zw
    #4%
  }%
  \hskip1.5truemm
  \ignorespaces
}

%% Older per-pattern commands, kept so that existing .tex files still compile
\long\def\renmeitwo#1#2#3#4#5#6{%
  \renmei{\renmeiname{#1}{#2}{#3}\renmeiname{#4}{#5}{#6}}}
\long\def\renmeithree#1#2#3#4#5#6#7#8#9{%
  \renmei{\renmeiname{#1}{#2}{#3}\renmeiname{#4}{#5}{#6}\renmeiname{#7}{#8}{#9}}}
\long\def\renmeifour#1#2#3#4#5#6#7#8#9{%
  \renmei{\renmeiname{#1}{#2}{#3}\renmeiname{#1}{#4}{#5}\renmeiname{#1}{#6}{#7}\renmeiname{#1}{#8}{#9}}}
\long\def\renmeitwowithspace#1#2#3#4#5{%
  \renmei{\renmeinamewithspace{#1}{#2}{#3}\renmeiname{#1}{#4}{#5}}}
%% TeX command names cannot contain digits: this defines \renmeithreewithspace,
%% which must be followed by a literal "2"
\long\def\renmeithreewithspace2#1#2#3#4#5#6#7#8{%
  \renmei{\renmeinamewithspace{#1}{#4}{#5}\renmeiname{#1}{#2}{#3}\renmeiname{#6}{#7}{#8}}}
\long\def\renmeithreewithspaceboth#1#2#3#4#5#6#7{%
  \renmei{\renmeinamewithspace{#1}{#4}{#5}\renmeinamewithspace{#1}{#2}{#3}\renmeiname{#1}{#6}{#7}}}

%% Make a address-side
\newcommand{\addaddress}[5] {
  % #1 : Receiver name
  % #2 : Receiver name suffix
  % #3 : Receiver postcode
  % #4 : Receiver address 1
  % #5 : Receiver address 2
  \clearpage
  \refstepcounter{section}
  \addcontentsline{toc}{section}{#1}
  \noindent %
  % Measure renmei outside of picture environment if needed
  % Check if #2 (honorific) is empty - if so, it's a renmei case
  \def\renmei@temp{#2}%
  \def\renmei@empty{}%
  \ifx\renmei@temp\renmei@empty
    % Renmei case - measure the total width of the columns
    \setbox\@tempboxa=\hbox{\kanjiskip=.3zw\fontsize{27pt}{0pt}\selectfont#1}%
  \fi
  \begin{picture}(100,148)(0,0)%
    \put(43,136){ %
      \vtop to 8truemm{\vfil\hbox{\fontsize{15pt}{0pt}\selectfont%
        \hbox to 7truemm{\hfil\StrChar{#3}{1}\hfil}%
        \hbox to 7truemm{\hfil\StrChar{#3}{2}\hfil}%
        \hbox to 7truemm{\hfil\StrChar{#3}{3}\hfil}\hskip0.4truemm
        \hbox to 6.8truemm{\hfil\StrChar{#3}{4}\hfil}%
        \hbox to 6.8truemm{\hfil\StrChar{#3}{5}\hfil}%
        \hbox to 6.8truemm{\hfil\StrChar{#3}{6}\hfil}%
        \hbox to 6.8truemm{\hfil\StrChar{#3}{7}\hfil}%
    }\vfil}}
    \put(83,120){\fontsize{15pt}{0pt}\selectfont%
        \parbox<t>[t]{90truemm}{\@fitline{90truemm}{15}{#4}#4}}
    \put(75,120){\fontsize{15pt}{0pt}\selectfont%
        \parbox<t>[t]{90truemm}{\@fitline{90truemm}{15}{#5}\hfil#5}}
    \ifx\renmei@temp\renmei@empty
      % Renmei case - each name is a \parbox<t>[t], so it hangs down from y=110mm.
      % The space between the sender's address (ends at x=29mm) and the
      % recipient's second address line (starts at x=75mm) is available.
      % Normally start at x=41.31mm; when the names would reach the address
      % (4 names or more), shift them left, and scale them down if still too wide.
      \@tempdima=\wd\@tempboxa
      \ifdim\@tempdima>42.5truemm \@tempdima=42.5truemm \fi
      \@tempdimb=73.5truemm
      \advance\@tempdimb by -\@tempdima
      \ifdim\@tempdimb>41.31truemm \@tempdimb=41.31truemm \fi
      \put(\@tempdimb,110){\kanjiskip=.3zw\fontsize{27pt}{0pt}\selectfont%
        \adjustbox{max width=42.5truemm}{#1}%
      }%
    \else
      % Single name case
      % Position at original location (50mm from left)
      \put(50,120){\kanjiskip=.3zw\fontsize{27pt}{0pt}\selectfont%
        \parbox<t>[t]{90truemm}{\@fitline{90truemm}{27}{#1\hskip1zw#2}\hfil#1\hskip1zw#2\hfil}%
      }%
    \fi
    \put(25,85){\fontsize{12pt}{0pt}\selectfont%
        \parbox<t>[t]{55truemm}{\@fitline{55truemm}{12}{\@senderaddressa}\@senderaddressa}}
    \put(19,85){\fontsize{12pt}{0pt}\selectfont%
        \parbox<t>[t]{55truemm}{\@fitline{55truemm}{12}{\@senderaddressb}\@senderaddressb}}
    % Check if sender name is renmei command by checking if it starts with \renmei
    % We check if the first token of @sendernamecmd is a renmei command
    \def\sender@isrenmei{0}%
    % Check if @sendernamecmd is empty first
    \def\sender@empty{}%
    \ifx\@sendernamecmd\sender@empty
      % Empty sender name - skip renmei check
    \else
      \begingroup
        % Extract the first token of @sendernamecmd and check if it's a renmei command
        \def\sender@checkrenmei##1##2\@nil{%
          \def\sender@firsttoken{##1}%
          \def\sender@renmei{\renmei}%
          \def\sender@renmeitwo{\renmeitwo}%
          \def\sender@renmeitwowithspace{\renmeitwowithspace}%
          \def\sender@renmeithree{\renmeithree}%
          \def\sender@renmeithreewithspace{\renmeithreewithspace}%
          \def\sender@renmeithreewithspaceboth{\renmeithreewithspaceboth}%
          \def\sender@renmeifour{\renmeifour}%
          \ifx\sender@firsttoken\sender@renmei\gdef\sender@isrenmei{1}\fi
          \ifx\sender@firsttoken\sender@renmeitwo\gdef\sender@isrenmei{1}\fi
          \ifx\sender@firsttoken\sender@renmeitwowithspace\gdef\sender@isrenmei{1}\fi
          \ifx\sender@firsttoken\sender@renmeithree\gdef\sender@isrenmei{1}\fi
          \ifx\sender@firsttoken\sender@renmeithreewithspace\gdef\sender@isrenmei{1}\fi
          \ifx\sender@firsttoken\sender@renmeithreewithspaceboth\gdef\sender@isrenmei{1}\fi
          \ifx\sender@firsttoken\sender@renmeifour\gdef\sender@isrenmei{1}\fi
        }%
        \expandafter\sender@checkrenmei\@sendernamecmd\@nil
      \endgroup
    \fi
    \ifnum\sender@isrenmei=1
      % Renmei case for sender
      % Renmei commands are designed for 27pt (recipient), but sender uses 15pt:
      % scale by 15/27 = 0.556, and further down if the names (3 or more) would
      % reach the sender's second address line, which starts at x=19mm.
      \put(5,85){\kanjiskip=0.3zw\fontsize{15pt}{0pt}\selectfont%
        \adjustbox{scale=0.556,max width=13.4truemm,valign=t}{\@sendernamecmd}%
      }%
    \else
      % Single name case for sender
      % Position: center between left edge (0mm) and address left edge (19mm) = 9.5mm
      \put(9.5,85){\kanjiskip=0.3zw\fontsize{15pt}{0pt}\selectfont%
        \parbox<t>[t]{55truemm}{\@fitline{55truemm}{15}{\@sendername}\hfil\@sendername}\hfil}
    \fi
    \put(4.5,25){ %
      \vtop to 6.5truemm{\vfil\hbox{\fontsize{12pt}{0pt}\selectfont%
        \hbox to 4truemm{\hfil\StrChar{\@senderpostcode}{1}\hfil}%
        \hbox to 4truemm{\hfil\StrChar{\@senderpostcode}{2}\hfil}%
        \hbox to 4truemm{\hfil\StrChar{\@senderpostcode}{3}\hfil}\hskip1truemm %
        \hbox to 4truemm{\hfil\StrChar{\@senderpostcode}{4}\hfil}%
        \hbox to 4truemm{\hfil\StrChar{\@senderpostcode}{5}\hfil}%
        \hbox to 4truemm{\hfil\StrChar{\@senderpostcode}{6}\hfil}%
        \hbox to 4truemm{\hfil\StrChar{\@senderpostcode}{7}\hfil}%
    }\vfil}}
  \end{picture} %
}
