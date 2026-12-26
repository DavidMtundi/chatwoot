const files = import.meta.glob('../locale/sl/*.json', {
  eager: true,
  import: 'default',
});

export default Object.assign({}, ...Object.values(files));
