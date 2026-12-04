-- Módulo compartido entre servidor y cliente
local Hello = {}

function Hello.saludar(nombre: string): string
	return "Hola, " .. nombre
end

return Hello
