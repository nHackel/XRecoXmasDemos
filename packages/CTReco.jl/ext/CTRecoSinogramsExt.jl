# Sinograms' `fdk` for the FDK plans of CTReco. Sinograms' geometries become geometries of
# CTOperators through the Sinograms extension of CTOperators, which FDK calls.
module CTRecoSinogramsExt

using CTReco, Sinograms

Sinograms.fdk(plan::CTReco.FDK, proj::AbstractArray) = plan * proj

end
