defmodule Acomo.Photos do
  @moduledoc """
  Fotos de evidencia de los reportes. Se guardan en disco (`:uploads_dir`) y
  solo se muestran en la moderación: pueden tener placas o caras.
  """

  @name ~r/\A[a-f0-9]{32}\.(jpg|jpeg|png|webp)\z/

  def dir, do: Application.fetch_env!(:acomo, :uploads_dir)

  @doc "Copia el archivo subido y devuelve el nombre con el que quedó guardado."
  def store!(tmp_path, client_name) do
    ext = client_name |> Path.extname() |> String.downcase()
    name = Base.encode16(:crypto.strong_rand_bytes(16), case: :lower) <> ext
    File.mkdir_p!(dir())
    File.cp!(tmp_path, Path.join(dir(), name))
    name
  end

  @doc "Ruta en disco de una foto, o nil si el nombre no es válido."
  def path(name) when is_binary(name) do
    if Regex.match?(@name, name), do: Path.join(dir(), name)
  end

  def path(_), do: nil

  def delete(name) do
    if p = path(name), do: File.rm(p)
    :ok
  end
end
