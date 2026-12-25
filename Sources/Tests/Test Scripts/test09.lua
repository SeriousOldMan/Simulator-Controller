-- test09
-- Test to see if we:
-- * can handle external references.


extern("MsgBox")("Hello!")

method = extern("AnswerClass.question")

if method("Question", 41) == 42 then
	print("Success")
else
	print("Failure")
end
