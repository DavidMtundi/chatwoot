const files = import.meta.glob('../locale/pt/*.json', {
  eager: true,
  import: 'default',
});

export default Object.assign({}, ...Object.values(files));
