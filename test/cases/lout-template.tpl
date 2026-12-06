# A user's template
@SysInclude { doc }
@Doc @Text @Begin
$if(lout-doc)$
# a doc
$endif$
$if(lout-lang)$
# language $lout-lang$
$endif$
$if(lout-pagetype)$
# page type $lout-pagetype$
$endif$
$if(numbersections)$
# numbered
$endif$
@Display @Heading { $title$ }
$body$
@End @Text
