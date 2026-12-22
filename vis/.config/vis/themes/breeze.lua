-- breeze

-- primary colors
local prim_black =   '#31363b'
local prim_red =     '#ed1515'
local prim_green =   '#11d116'
local prim_yellow =  '#f67400'
local prim_blue =    '#1d99f3'
local prim_magenta = '#9b59b6'
local prim_cyan =    '#1abc9c'
local prim_white =   '#fcfcfc'

-- bright colors
local bright_black =   '#7f8c8d'
local bright_red =     '#c0392b'
local bright_green =   '#1cdc9a'
local bright_yellow =  '#fdbc4b'
local bright_blue =    '#3daee9'
local bright_magenta = '#8e44ad'
local bright_cyan =    '#16a085'
local bright_white =   '#ffffff'

-- dim colors
local dim_black =   '#31363b'
local dim_red =     '#783228'
local dim_green =   '#17a262'
local dim_yellow =  '#b65619'
local dim_blue =    '#1b668f'
local dim_magenta = '#614a73'
local dim_cyan =    '#186c60'
local dim_white =   '#63686d'

-- stuff in quotes
vis.lexers.STYLE_STRING = 'fore:'..dim_green

-- comments
vis.lexers.STYLE_COMMENT = 'fore:'..dim_white..',italics'

-- line numbers
vis.lexers.STYLE_LINENUMBER = 'fore:'..dim_black
vis.lexers.STYLE_LINENUMBER_CURSOR = 'fore:'..dim_white

-- operators
vis.lexers.STYLE_OPERATOR = 'fore:'..bright_yellow

-- variables
vis.lexers.STYLE_VARIABLE = 'fore:'..bright_yellow

-- keywords (f. e. local, end, function)
vis.lexers.STYLE_KEYWORD = 'fore:'..dim_cyan..',bold'

-- function
vis.lexers.STYLE_FUNCTION = 'fore:'..bright_blue

-- selection
vis.lexers.STYLE_SELECTION = 'back:'..bright_red..',fore:'..prim_black..',bold'

-- numbers
vis.lexers.STYLE_NUMBER = 'fore:'..bright_blue

-- bar
vis.lexers.STYLE_STATUS_FOCUSED = 'back:'..dim_black.. ',fore:#eff0f1'

--------------
-- markdown --
--------------

-- header
vis.lexers.STYLE_HEADING_H1 = 'fore:'..prim_blue..',bold'
vis.lexers.STYLE_HEADING_H2 = 'fore:'..prim_cyan..',bold'
vis.lexers.STYLE_HEADING_H3 = 'fore:'..bright_yellow..',bold'
vis.lexers.STYLE_HEADING_H4 = 'fore:'..bright_green..',bold'

-- links
vis.lexers.STYLE_LINK = 'fore:'..bright_cyan

-- lists
vis.lexers.STYLE_LIST = 'fore:'..bright_red

-- horizontal line
vis.lexers.STYLE_HR = 'fore:'..bright_blue
