-- test09
-- Test to see if we:
-- * can handle external references.


if extern("AnswerClass.question")("Question", 41) == 42 then
	print("Success")
else
	print("Failure")
end
