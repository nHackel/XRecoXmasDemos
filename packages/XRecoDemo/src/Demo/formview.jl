# The display of a RecoForm with the widgets of Atelier.jl

function errortext(e)
  e isa AbstractImageReconstruction.PlanError || e isa ArgumentError || e isa AssertionError || return sprint(showerror, e)
  return first(split(sprint(showerror, e), '\n'))
end

"""
    formview(session, form)

The entries of `form` as labelled inputs. An input writes the plan and follows changes of the plan. If the plan
rejects a value, the message is shown below the input.
"""
formview(session, form::RecoForm) = column((entryview(session, form, e) for e in form.entries)...)

function entryview(session, form::RecoForm, e::FormEntry)
  error = Observable("")
  value = getvalue(form, e)
  help = RecoForms.helptext(form, e)
  label = isempty(e.unit) ? e.label : "$(e.label) ($(e.unit))"
  function write(x)
    isequal(getvalue(form, e), x) && return error[] = ""
    try
      setvalue!(form, e, x)
      error[] = ""
    catch err
      error[] = errortext(err)
    end
  end
  # An Observable with the value of the plan, converted by `show`; `parse` converts it back
  function linked(show, parse = identity)
    input = Observable(show(value))
    on(x -> write(parse(x)), input)
    on(form.plan, e.path) do x
      ismissing(x) || isequal(input[], show(x)) || (input[] = show(x))
    end
    return input
  end

  if !isnothing(e.choices)
    named(x) = (i = findfirst(c -> isequal(last(c), x), e.choices); isnothing(i) ? "" : first(e.choices[i]))
    input = linked(named, name -> last(e.choices[findfirst(c -> first(c) == name, e.choices)]))
    return field(label, select(session, input, [name => name for (name, _) in e.choices]); help, error)
  elseif value isa Bool
    return switch(linked(identity), label; help = something(help, ""))
  elseif value isa Integer && !isnothing(e.limits)
    input = linked(Int)
    range = Int(e.limits[1]):Int(something(e.step, 1)):Int(e.limits[2])
    return field(label, slider(session, input, range); value = input, help, error)
  elseif value isa Real
    lower, upper = something(e.limits, (-Inf, Inf))
    input = linked(value isa Integer ? Int : Float64)
    step = value isa Integer ? Int(something(e.step, 1)) : something(e.step, 0.1)
    return field(label, numberinput(session, input; min = lower, max = upper, step); help, error)
  else
    throw(ArgumentError("no input for `$(e.key)` with a value of type $(typeof(value)); give the entry `choices`"))
  end
end
