-- test09
-- Test to see if we:
-- * can handle external references.


extern("MsgBox")("Hello!")

method = extern("GlobalClass.testMethod")

if method(42) == 84 then
	print("Success")
else
	print("Failure")
end
