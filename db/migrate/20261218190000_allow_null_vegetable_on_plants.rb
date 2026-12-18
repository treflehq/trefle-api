# plants.vegetable defaulted to false and refused NULL, so every plant said
# "not a vegetable" whether or not anything was known (#351). Unknown is NULL
# from now on; Migrators::UnsourcedVegetable empties the existing falses.
#
# Safe for the canary: the previous release still writes true or false, which
# the column keeps accepting. Reversible while no NULL has been written.
class AllowNullVegetableOnPlants < ActiveRecord::Migration[8.1]
  def change
    change_column_default :plants, :vegetable, from: false, to: nil
    change_column_null :plants, :vegetable, true
  end
end
