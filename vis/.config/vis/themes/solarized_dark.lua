-----------------------------
-- drowning in deep oceans --
-----------------------------

local prim_black =    '#184956'
local prim_red =      '#fa5750'
local prim_green =    '#75b938'
local prim_yellow =   '#dbb32d'
local prim_blue =     '#4695f7'
local prim_magenta =  '#f275be'
local prim_cyan =     '#41c7b9'
local prim_white =    '#72898f'

local bright_black =    '#2d5b69'
local bright_red =      '#ff665c'
local bright_green =    '#84c747'
local bright_yellow =   '#ebc13d'
local bright_blue =     '#58a3ff'
local bright_magenta =  '#ff84cd'
local bright_cyan =     '#53d6c7'
local bright_white =    '#cad8d9'

local dim_black =    '#184956'
local dim_red =      '#fa5750'
local dim_green =    '#75b938'
local dim_yellow =   '#dbb32d'
local dim_blue =     '#4695f7'
local dim_magenta =  '#f275be'
local dim_cyan =     '#41c7b9'
local dim_white =    '#72898f'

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
vis.lexers.STYLE_KEYWORD = 'fore:'..dim_blue

-- function
vis.lexers.STYLE_FUNCTION = 'fore:'..bright_blue

-- selection
vis.lexers.STYLE_SELECTION = 'back:'..bright_cyan..',fore:'..prim_black..',bold'

-- numbers
vis.lexers.STYLE_NUMBER = 'fore:'..bright_blue

-- bar
vis.lexers.STYLE_STATUS_FOCUSED = 'back:'..dim_black..',fore:'..prim_white

--------------
-- markdown --
--------------

-- header
vis.lexers.STYLE_HEADING_H1 = 'fore:'..prim_blue
vis.lexers.STYLE_HEADING_H2 = 'fore:'..prim_magenta..',bold'
vis.lexers.STYLE_HEADING_H3 = 'fore:'..bright_yellow..',bold'
vis.lexers.STYLE_HEADING_H4 = 'fore:'..bright_green..',bold'

-- lists
vis.lexers.STYLE_LIST = 'fore:'..bright_red

-- horizontal line
vis.lexers.STYLE_HR = 'fore:'..bright_blue
