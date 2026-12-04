"""
    lower(tape::Tape{CPUCore}, cluster::CDAGCluster)

Lowers the given [`Tape`](@ref) down to an `Expr` containing all calls in
order, first the input assignments (which may be empty if this is not the
starting device), then all of the schedule tasks.

The cluster is required to set up the device managers correctly.
"""
function lower(tape::Tape{CPUCore}, cluster::CDAGCluster)
    return Expr(
        :block,
        device_manager_setup_code(tape.device.id, cluster),
        lower_to_expr.(tape.input_assignment_code, Ref(acc_type(tape)))...,
        # TODO: fix this for tape_files, produces invalid code otherwise
        #Expr(:noinline, true),
        lower_to_expr.(tape.schedule, Ref(acc_type(tape)))...,
        #Expr(:noinline, false),
        device_manager_destroy_code(tape.device.id),
        Expr(:return, is_entry_device(cluster, tape.device) ? tape.output_symbol : nothing)
    )
end


"""
    tape_function(
        tape::Tape,
        cluster::CDAGCluster,
        context_module::Module
    )

Return a callable function containing the complete function definition
generated from the given [`Tape`](@ref). The context module should be set to
`@__MODULE__` by the caller to ensure functions from their context module can
be seen inside the generated function.

The [`CDAGCluster`](@ref) is required to set up the device managers correctly.
"""
function tape_function(tape::Tape, cluster::CDAGCluster, context_module::Module)
    global INITIALIZED_MODULES
    if !(context_module in INITIALIZED_MODULES)
        RuntimeGeneratedFunctions.init(context_module)
        push!(INITIALIZED_MODULES, context_module)
    end

    function_signature = if is_entry_device(cluster, tape.device)
        Expr(:call, Symbol("compute_$(tape.device.id)"), :input)
    else
        Expr(:call, Symbol("compute_$(tape.device.id)"))
    end

    function_body = lower(tape, cluster)

    expr = Expr(
        :function,
        function_signature,
        function_body
    )

    return invokelatest(RuntimeGeneratedFunction, @__MODULE__, context_module, expr)
end

function tape_files(tape_rack::TapeRack, cluster::CDAGCluster, context_module::Module; path::String = "./out/")
    mkpath(path)

    files = String[]

    for (dev, tape) in tape_rack.tapes
        dev_id = dev.id
        function_body = lower(tape, cluster)

        filename = if is_entry_device(cluster, dev)
            "entry_dev_$(dev_id).jl"
        else
            "dev_$(dev_id).jl"
        end

        filepath = joinpath(path, filename)
        push!(files, filepath)

        dev_id_san = replace(string(dev_id), "-" => "_")

        function_signature = if is_entry_device(cluster, dev)
            "function compute_$(dev_id_san)(input)"
        else
            "function compute_$(dev_id_san)()"
        end

        open(filepath, "w") do f
            println(f, "using ComputableDAGs")
            println(f, "using ComputableDAGs: ZMQDeviceManager, CDAGCluster, Machine, CPU")
            println(f, "using $(context_module)")
            println(f, "using UUIDs")
            println(f, "\n")
            println(f, function_signature)
            println(f, function_body)
            println(f, "end")
            println(f, "\n")
            if !is_entry_device(cluster, dev)
                println(f, "compute_$(dev_id_san)()")
            end
        end
    end
    return files
end

"""
    lower(tape_rack::TapeRack, cluster::CDAGCluster, context_module::Module)

Lowers the entire given [`TapeRack`](@ref).
"""
function lower(tape_rack::TapeRack, cluster::CDAGCluster, context_module::Module)
    functions = tape_function.(tape_rack.tapes, Ref(cluster), Ref(context_module))

    # TODO fix
    return functions
end
