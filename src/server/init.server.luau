--!strict
-- Server entry: start every service in the right order.
local Services = script.Services
local Data = require(Services.Data)
local Goals = require(Services.Goals)
local Plots = require(Services.Plots)
local Dig = require(Services.Dig)
local Nests = require(Services.Nests)
local Pets = require(Services.Pets)
local Eggs = require(Services.Eggs)
local Shop = require(Services.Shop)
local Dev = require(Services.Dev)
local Settings = require(Services.Settings)

Plots.start()
Nests.reserveChambers() -- before the field is built
Dig.start()
Nests.start()
Pets.start()
Eggs.start()
Shop.start()
Dev.start()
Settings.start()
Goals.start()
Data.start() -- last: loading players fires the onLoaded callbacks above
