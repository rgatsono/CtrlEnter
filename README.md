# CtrlEnter

AutoHotkey script to launch SQL queries with Management Studio
by using CTRL+Enter (as TOAD/SQL Developer) instead of selecting lines and using F5.

Some of the features : 
- launch one unique query (simple or complexe) which is in current line and spread over multiple lines (before and/or after the current one)
- blank lines can be used inside a complex query, only between SELECT / FROM / HAVING / WHERE / UNION ... clause, so symplify the view of the differents parts of the query
- if current line is blank, the script will search for lines before (up to 100 lines before) 

Useful when you have multiple queries in you window and quickly want to launch one of them.
Not done to launch full script of stored procedure/function, as they consist of multiples independants queries. 

You need to have AutoHotkey 2.0 installed to use the script.
Just type AutoHotkey in google to have their web site, download and install their application. It's completefy free and well done.


After decades of Management Studio, when i started using TOAD and SQL Developer some years ago, i completely feel in love of this shortcut.
I was deceived to not be able to do it also in Management Studio, so i decided to write this AutoHotkey script, to have the same functionnality.

Feel free to use and update (just keep my name ...)
For any comments or bugs, don't hesite to contact me :
- email : ghislain.romeo.gatsono@gmail.com
- Linkedin : https://www.linkedin.com/in/gatsono-romeo/


Written by GATSONO Roméo. 
Version 1.3 
Last update : 2026-04-07
