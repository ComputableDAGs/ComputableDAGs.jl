"""
	get_acc_type(::Tape{ACC_T}) where {ACC_T}
"""
function acc_type(::Tape{ACC_T}) where {ACC_T}
    return ACC_T
end
